-- Execute with psql -v ON_ERROR_STOP=1 on a migrated local Supabase database.
begin;
do $$
declare
  owner_id uuid := gen_random_uuid();
  guest uuid;
  snapshot jsonb;
  rid uuid;
  code text;
  first_guest uuid;
begin
  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  snapshot := public.room_action('create');
  rid := (snapshot->>'room_id')::uuid;
  code := snapshot->>'code';
  assert (snapshot->>'admin')::boolean;
  for i in 2..32 loop
    guest := gen_random_uuid();
    if i=2 then first_guest := guest; end if;
    perform set_config('request.jwt.claim.sub',guest::text,true);
    snapshot := public.room_action('join',null,code);
    assert (snapshot->>'count')::int=least(i,30);
    if i>30 then assert (snapshot->>'position')::int=i-30; end if;
  end loop;
  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  snapshot := public.room_action('start',rid);
  assert snapshot->>'game_id' is not null;
  perform public.room_action('leave',rid);
  perform set_config('request.jwt.claim.sub',first_guest::text,true);
  snapshot := public.room_action('state',rid);
  assert (snapshot->>'admin')::boolean;
  assert (snapshot->>'count')::int=30;
  update room_internal.members set seen=now()-interval '31 seconds' where room_id=rid and user_id<>first_guest;
  snapshot := public.room_action('state',rid);
  assert (snapshot->>'count')::int=1;
  assert snapshot->>'paused_at' is not null;
  update room_internal.rooms set paused_at=now()-interval '5 minutes' where id=rid;
  snapshot := public.room_action('state',rid);
  assert snapshot->>'game_id' is null;
  perform public.room_action('leave',rid);
  update room_internal.rooms set empty_at=now()-interval '5 minutes' where id=rid;
  perform room_internal.sweep();
  assert public.room_action('state',rid)->>'error'='ROOM_CLOSED';
  assert public.room_action('join',null,code)->>'error'='ROOM_CLOSED';
  assert public.room_action('join_invite',null,code)->>'error'='ROOM_CLOSED';
  -- Simulate code reuse and compare old URLs, current URLs and manual entry.
  insert into room_internal.rooms(code) values(code) returning id into rid;
  assert public.room_action('join_invite',(snapshot->>'room_id')::uuid,code)->>'error'='ROOM_CLOSED';
  assert public.room_action('join_invite',null,code)->>'error'='ROOM_CLOSED';
  assert public.room_action('join_invite',gen_random_uuid(),code)->>'error'='INVALID_CODE';
  assert public.room_action('join_invite',rid,code)->>'room_id'=rid::text;
  assert public.room_action('join',null,code)->>'room_id'=rid::text;
end $$;
rollback;
