create schema room_internal;
revoke all on schema room_internal from public, anon, authenticated;
create table room_internal.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null check (code ~ '^[0-9]{6}$'),
  admin_id uuid,
  game_id uuid,
  paused_at timestamptz,
  empty_at timestamptz,
  closed boolean not null default false
);
create unique index live_code on room_internal.rooms(code) where not closed;
create table room_internal.members (
  seq bigint generated always as identity primary key,
  room_id uuid not null references room_internal.rooms,
  user_id uuid not null,
  participant_id uuid not null unique default gen_random_uuid(),
  disconnected boolean not null default false,
  active boolean not null default false,
  seen timestamptz not null default now(),
  unique(room_id,user_id)
);
create table room_internal.attempts (
  user_id uuid primary key, failures int not null default 0, blocked_until timestamptz
);
-- Call with the room row locked. A heartbeat is expected every two seconds.
create function room_internal.refresh(rid uuid) returns void language plpgsql
set search_path = room_internal, pg_temp as $$
declare n int;
begin
  update members set active=false, disconnected=true
    where room_id=rid and active and seen <= now()-interval '30 seconds';
  delete from members where room_id=rid and not disconnected and seen <= now()-interval '30 seconds';
  select count(*) into n from members where room_id=rid and active;
  update members set active=true where seq in
    (select seq from members where room_id=rid and not active and not disconnected and seen > now()-interval '6 seconds'
     order by seq limit greatest(0,30-n));
  select count(*) into n from members where room_id=rid and active;
  update rooms set admin_id=coalesce(
    (select user_id from members where room_id=rid and active and user_id=rooms.admin_id),
    (select user_id from members where room_id=rid and active order by seq limit 1)),
    empty_at=case when n=0 then coalesce(empty_at,now()) end,
    paused_at=case when game_id is not null and n<4 then coalesce(paused_at,now()) end
    where id=rid;
  update rooms set game_id=null, paused_at=null where id=rid and paused_at <= now()-interval '5 minutes';
  update rooms set closed=true where id=rid and empty_at <= now()-interval '5 minutes';
end $$;

create function public.room_action(action text, room_id_arg uuid default null, code_arg text default null)
returns jsonb language plpgsql security definer set search_path=room_internal,pg_temp as $$
declare
  uid uuid := auth.uid();
  r rooms;
  m members;
  a attempts;
  n int;
begin
  if uid is null then raise exception 'AUTH_REQUIRED'; end if;
  if action='create' then
    loop
      insert into rooms(code) values(lpad(floor(random()*1000000)::int::text,6,'0'))
      on conflict do nothing returning * into r;
      exit when found;
    end loop;
  elsif action='join' then
    insert into attempts(user_id) values(uid) on conflict do nothing;
    select * into a from attempts where user_id=uid for update;
    if a.blocked_until > now() then return jsonb_build_object('error','RATE_LIMIT','until',a.blocked_until); end if;
    select * into r from rooms where code=code_arg and not closed for update;
    if not found then
      a.failures := case when a.blocked_until is null then a.failures+1 else 1 end;
      update attempts set failures=a.failures, blocked_until=case when a.failures>=5 then now()+interval '1 minute' end
      where user_id=uid returning * into a;
      return jsonb_build_object('error',case when a.blocked_until is null then 'INVALID_CODE' else 'RATE_LIMIT' end,'until',a.blocked_until);
    end if;
    delete from attempts where user_id=uid;
  else
    select * into r from rooms where id=room_id_arg for update;
    if not found then return jsonb_build_object('error','ROOM_CLOSED'); end if;
  end if;
  perform refresh(r.id);
  if (select closed from rooms where id=r.id) then return jsonb_build_object('error','ROOM_CLOSED'); end if;
  if action in ('join','create') then
    insert into members(room_id,user_id) values(r.id,uid)
    on conflict(room_id,user_id) do update set seen=now();
    update members set seq=default, disconnected=false
      where room_id=r.id and user_id=uid and disconnected;
  else
    if action='state' then
      update members set seq=default, disconnected=false
        where room_id=r.id and user_id=uid and disconnected;
    end if;
    update members set seen=now() where room_id=r.id and user_id=uid returning * into m;
    if not found then return jsonb_build_object('error','NOT_MEMBER'); end if;
    if action='leave' then
      delete from members where seq=m.seq;
    elsif action in ('start','end') then
      select * into r from rooms where id=r.id;
      if r.admin_id is distinct from uid then raise exception 'ADMIN_REQUIRED'; end if;
      select count(*) into n from members where room_id=r.id and active;
      if action='start' and n>=4 and r.game_id is null then
        update rooms set game_id=gen_random_uuid() where id=r.id;
      elsif action='end' and r.game_id is not null then
        update rooms set game_id=null,paused_at=null where id=r.id;
      else raise exception 'INVALID_GAME_STATE';
      end if;
    elsif action <> 'state' or action is null then raise exception 'INVALID_ACTION';
    end if;
  end if;
  perform refresh(r.id);
  if action='leave' then return '{"left":true}'::jsonb; end if;
  select * into r from rooms where id=r.id;
  select * into m from members where room_id=r.id and user_id=uid;
  return jsonb_build_object('room_id',r.id,'code',r.code,'admin',r.admin_id=uid,
    'game_id',r.game_id,'paused_at',r.paused_at,
    'count',(select count(*) from members where room_id=r.id and active),
    'position',case when not m.active then (select count(*) from members where room_id=r.id and not active and not disconnected and seq<=m.seq) end);
end $$;
revoke all on function public.room_action(text,uuid,text) from public, anon;
grant execute on function public.room_action(text,uuid,text) to authenticated;

create function room_internal.sweep() returns void language plpgsql as $$
declare rid uuid;
begin
  for rid in select id from room_internal.rooms where not closed order by id for update skip locked loop
    perform room_internal.refresh(rid);
  end loop;
end $$;
