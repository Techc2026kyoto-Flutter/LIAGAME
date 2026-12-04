create index rooms_code_history on room_internal.rooms(code) where closed;

create or replace function public.room_action(action text, room_id_arg uuid default null, code_arg text default null)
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
  elsif action in ('join','join_invite') then
    insert into attempts(user_id) values(uid) on conflict do nothing;
    select * into a from attempts where user_id=uid for update;
    if a.blocked_until > now() then return jsonb_build_object('error','RATE_LIMIT','until',a.blocked_until); end if;
    -- Old links contain only the code. If it was recycled, fail closed.
    select * into r from rooms
      where code=code_arg and
        (action='join' or room_id_arg is null or id=room_id_arg)
      order by case when action='join_invite' and room_id_arg is null
                    then not closed else closed end
      limit 1 for update;
    if not found then
      a.failures := case when a.blocked_until is null then a.failures+1 else 1 end;
      update attempts set failures=a.failures, blocked_until=case when a.failures>=5 then now()+interval '1 minute' end
      where user_id=uid returning * into a;
      return jsonb_build_object('error',case when a.blocked_until is null then 'INVALID_CODE' else 'RATE_LIMIT' end,'until',a.blocked_until);
    end if;
    delete from attempts where user_id=uid;
    if r.closed then return jsonb_build_object('error','ROOM_CLOSED'); end if;
  else
    select * into r from rooms where id=room_id_arg for update;
    if not found then return jsonb_build_object('error','ROOM_CLOSED'); end if;
  end if;
  perform refresh(r.id);
  if (select closed from rooms where id=r.id) then return jsonb_build_object('error','ROOM_CLOSED'); end if;
  if action in ('join','join_invite','create') then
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
