create extension if not exists pg_cron;
select cron.schedule('liagame-room-cleanup','10 seconds','select room_internal.sweep()');
