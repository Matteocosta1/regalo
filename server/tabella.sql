-- Conta le richieste al giorno di ogni app. La legge e la scrive solo la funzione.
create table if not exists public.regalo_uso (
  app text not null,
  giorno date not null default (now() at time zone 'Europe/Rome')::date,
  richieste integer not null default 0,
  primary key (app, giorno)
);
alter table public.regalo_uso enable row level security;

create or replace function public.regalo_conta(quale text)
returns integer
language sql
security definer
set search_path = ''
as $$
  insert into public.regalo_uso (app, giorno, richieste)
  values (quale, (now() at time zone 'Europe/Rome')::date, 1)
  on conflict (app, giorno) do update set richieste = public.regalo_uso.richieste + 1
  returning richieste;
$$;
revoke all on function public.regalo_conta(text) from public, anon, authenticated;
grant execute on function public.regalo_conta(text) to service_role;
