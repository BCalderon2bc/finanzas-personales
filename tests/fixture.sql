-- Solo pruebas: base vacía local. NO ejecutar este archivo en Supabase.
create role authenticated;create role anon;create role service_role bypassrls;create schema auth;
create table auth.users(id uuid primary key);insert into auth.users values('11111111-1111-4111-8111-111111111111'),('22222222-2222-4222-8222-222222222222');
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
grant usage on schema auth,public to authenticated,anon,service_role;
create table public.credit_cards(id uuid default gen_random_uuid() primary key,user_id uuid,institution_id uuid,name text,card_reference text,network text,currency text default 'NIO'::text,credit_limit numeric default 0,annual_interest_rate numeric default 0,annual_fee numeric default 0,closing_day smallint,payment_day smallint,minimum_payment_rate numeric default 0,opened_on date,is_active boolean default true,notes text,created_at timestamp with time zone default now(),updated_at timestamp with time zone default now(),opening_balance numeric default 0,card_tier text default 'unspecified'::text,opening_balance_nio numeric default 0,opening_balance_usd numeric default 0,limit_exchange_rate numeric,card_product text default 'standard'::text,annual_interest_rate_nio numeric default 0,annual_interest_rate_usd numeric default 0);
grant select,insert,update,delete on public.credit_cards to authenticated;alter table public.credit_cards enable row level security;
create policy own on public.credit_cards for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.financial_institutions(id uuid default gen_random_uuid() primary key,name text,code text,institution_type text,country_code text default 'NI'::text,is_active boolean default true,created_at timestamp with time zone default now());
grant select,insert,update,delete on public.financial_institutions to authenticated;alter table public.financial_institutions enable row level security;
create policy own on public.financial_institutions for all to authenticated using(true) with check(true);
create table public.credit_card_statements(id uuid default gen_random_uuid() primary key,user_id uuid,credit_card_id uuid,currency text,closing_date date,due_date date,balance_due numeric,minimum_due numeric,notes text,is_archived boolean default false,is_voided boolean default false,created_at timestamp with time zone default now(),updated_at timestamp with time zone default now(),bonus_payment_date date,statement_group_id uuid,overdue_due numeric,charges_interest_due numeric,intra_financing_due numeric,bonifiable_interest_due numeric default 0,bonifiable_interest_status text default 'pending'::text);
grant select,insert,update,delete on public.credit_card_statements to authenticated;alter table public.credit_card_statements enable row level security;
create policy own on public.credit_card_statements for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.credit_card_statement_payments(payment_id uuid,statement_id uuid,user_id uuid,created_at timestamp with time zone default now());
grant select,insert,update,delete on public.credit_card_statement_payments to authenticated;alter table public.credit_card_statement_payments enable row level security;
create policy own on public.credit_card_statement_payments for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.credit_card_transactions(id uuid default gen_random_uuid() primary key,user_id uuid,credit_card_id uuid,account_id uuid,category_id uuid,transaction_type text,amount numeric,currency text,transaction_date timestamp with time zone default now(),description text,reference text,created_at timestamp with time zone default now(),is_voided boolean default false,void_reason text,voided_at timestamp with time zone,is_receivable_funding boolean default false,account_debit_amount numeric,account_debit_currency text,payment_exchange_rate numeric,charge_kind text,additional_card_id uuid,cash_advance_fee numeric,cash_advance_account_id uuid,excludes_from_limit boolean default false);
grant select,insert,update,delete on public.credit_card_transactions to authenticated;alter table public.credit_card_transactions enable row level security;
create policy own on public.credit_card_transactions for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.credit_card_statement_credits(id uuid primary key,user_id uuid,statement_id uuid,refund_id uuid,balance_credit numeric,minimum_credit numeric,is_removed boolean default false,created_at timestamp with time zone default now());
grant select,insert,update,delete on public.credit_card_statement_credits to authenticated;alter table public.credit_card_statement_credits enable row level security;
create policy own on public.credit_card_statement_credits for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.debts(id uuid default gen_random_uuid() primary key,user_id uuid,institution_id uuid,creditor_name text,description text,debt_type text default 'other'::text,currency text,original_amount numeric,annual_interest_rate numeric default 0,interest_method text default 'reducing_balance'::text,term_months integer,scheduled_payment numeric,start_date date,first_payment_date date,due_date date,payment_day smallint,status text default 'active'::text,notes text,created_at timestamp with time zone default now(),updated_at timestamp with time zone default now(),settled_automatically boolean default false);
grant select,insert,update,delete on public.debts to authenticated;alter table public.debts enable row level security;
create policy own on public.debts for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.debt_payments(id uuid default gen_random_uuid() primary key,user_id uuid,debt_id uuid,account_id uuid,payment_date timestamp with time zone default now(),principal_amount numeric default 0,interest_amount numeric default 0,fee_amount numeric default 0,currency text,reference text,notes text,created_at timestamp with time zone default now(),is_voided boolean default false,void_reason text,voided_at timestamp with time zone,insurance_amount numeric default 0,linked_transaction_id uuid);
grant select,insert,update,delete on public.debt_payments to authenticated;alter table public.debt_payments enable row level security;
create policy own on public.debt_payments for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.debt_installment_payments(payment_id uuid,installment_id uuid,user_id uuid,created_at timestamp with time zone default now());
grant select,insert,update,delete on public.debt_installment_payments to authenticated;alter table public.debt_installment_payments enable row level security;
create policy own on public.debt_installment_payments for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.debt_installments(id uuid default gen_random_uuid() primary key,user_id uuid,debt_id uuid,plan_id uuid,number integer,due_date date,currency text,amount numeric,notes text,is_archived boolean default false,is_voided boolean default false,created_at timestamp with time zone default now(),updated_at timestamp with time zone default now());
grant select,insert,update,delete on public.debt_installments to authenticated;alter table public.debt_installments enable row level security;
create policy own on public.debt_installments for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.receivable_loans(id uuid default gen_random_uuid() primary key,user_id uuid,borrower_name text,description text,principal_amount numeric,currency text,account_id uuid,is_historical boolean default false,loan_date timestamp with time zone default now(),due_date date,reference text,is_voided boolean default false,void_reason text,voided_at timestamp with time zone,created_at timestamp with time zone default now(),credit_card_id uuid,card_transaction_id uuid,exchange_rate numeric,is_sale_receivable boolean default false);
grant select,insert,update,delete on public.receivable_loans to authenticated;alter table public.receivable_loans enable row level security;
create policy own on public.receivable_loans for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.receivable_loan_payments(id uuid default gen_random_uuid() primary key,user_id uuid,loan_id uuid,account_id uuid,principal_amount numeric,interest_amount numeric default 0,currency text,payment_date timestamp with time zone default now(),reference text,is_voided boolean default false,void_reason text,voided_at timestamp with time zone,created_at timestamp with time zone default now(),exchange_rate numeric,applied_principal_amount numeric,account_amount numeric);
grant select,insert,update,delete on public.receivable_loan_payments to authenticated;alter table public.receivable_loan_payments enable row level security;
create policy own on public.receivable_loan_payments for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.recurring_expenses(id uuid default gen_random_uuid() primary key,user_id uuid,name text,amount numeric,currency text,category_id uuid,due_day smallint,starts_on date,ends_on date,is_active boolean default true,notes text default ''::text,created_at timestamp with time zone default now(),tracking_type text default 'fixed'::text,gross_amount numeric,discount_amount numeric default 0,split_count integer default 1);
grant select,insert,update,delete on public.recurring_expenses to authenticated;alter table public.recurring_expenses enable row level security;
create policy own on public.recurring_expenses for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table public.recurring_expense_payments(id uuid default gen_random_uuid() primary key,user_id uuid,recurring_expense_id uuid,period date,transaction_id uuid);
grant select,insert,update,delete on public.recurring_expense_payments to authenticated;alter table public.recurring_expense_payments enable row level security;
create policy own on public.recurring_expense_payments for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table if not exists public.app_user_preferences (
 user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
 preferred_currency text not null default 'NIO' check(preferred_currency in ('NIO','USD')),
 onboarding_done boolean not null default false,
 dashboard_order text[] not null default array['metrics','health','panels','extras','weekly','payments','cards','upcoming'],
 dashboard_hidden text[] not null default '{}',
 reminders_enabled boolean not null default true,
 reminder_days integer not null default 7 check(reminder_days between 0 and 30),
 reminder_kinds text[] not null default array['card_due','card_cut','debt','installment','receivable','service'],
 include_overdue boolean not null default true
);
grant select,insert,update,delete on public.app_user_preferences to authenticated;alter table public.app_user_preferences enable row level security;create policy own on public.app_user_preferences for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create table if not exists public.app_reminder_dismissals (
 user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,reminder_key text not null check(length(reminder_key)<=250),
 primary key(user_id,reminder_key)
);
grant select,insert,update,delete on public.app_reminder_dismissals to authenticated;alter table public.app_reminder_dismissals enable row level security;create policy own on public.app_reminder_dismissals for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create or replace function public.app_reminders_v1(p_today date) returns jsonb
language plpgsql stable security invoker set search_path='' as $f$
declare prefs public.app_user_preferences%rowtype;result jsonb;
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.';end if;
 if p_today is null or abs(p_today-current_date)>2 then raise exception 'Revisa la fecha del dispositivo.';end if;
 select * into prefs from public.app_user_preferences where user_id=auth.uid();
 if not found then prefs.reminders_enabled:=true;prefs.reminder_days:=7;prefs.include_overdue:=true;prefs.reminder_kinds:=array['card_due','card_cut','debt','installment','receivable','service'];end if;
 if not prefs.reminders_enabled then return '[]';end if;
 with months as(select (date_trunc('month',p_today)+m*interval '1 month')::date as first from generate_series(-1,1)m),
 items as(
  select 'card_cut:'||c.id||':'||d.day as key,'card_cut'::text as kind,c.id as entity_id,'Corte de tarjeta · '||coalesce(b.name,'Banco')||case when c.card_reference is null then '' else ' · ••'||right(regexp_replace(c.card_reference,'[^0-9]','','g'),4) end as title,d.day as due_date,c.currency,null::numeric as amount
  from public.credit_cards c left join public.financial_institutions b on b.id=c.institution_id cross join months m
  cross join lateral(select m.first+(least(c.closing_day,extract(day from m.first+interval '1 month - 1 day')::int)-1) as day)d
  where c.user_id=auth.uid() and c.is_active and c.closing_day is not null
  union all
  select 'card_due:'||s.id,'card_due',s.credit_card_id,'Pago de tarjeta · '||coalesce(b.name,'Banco')||case when c.card_reference is null then '' else ' · ••'||right(regexp_replace(c.card_reference,'[^0-9]','','g'),4) end,s.due_date,s.currency,
   greatest(s.balance_due-coalesce((select sum(t.amount) from public.credit_card_statement_payments l join public.credit_card_transactions t on t.id=l.payment_id and t.user_id=auth.uid() and not t.is_voided and t.transaction_type='payment' and t.currency=s.currency and t.credit_card_id=s.credit_card_id where l.user_id=auth.uid() and l.statement_id=s.id),0)
    -coalesce((select sum(x.balance_credit) from public.credit_card_statement_credits x join public.credit_card_transactions t on t.id=x.refund_id and t.user_id=auth.uid() and not t.is_voided and t.transaction_type='refund' and t.currency=s.currency and t.credit_card_id=s.credit_card_id where x.user_id=auth.uid() and x.statement_id=s.id and not x.is_removed),0),0)
  from public.credit_card_statements s join public.credit_cards c on c.id=s.credit_card_id and c.user_id=auth.uid() left join public.financial_institutions b on b.id=c.institution_id
  where s.user_id=auth.uid() and not s.is_voided and not s.is_archived
  union all
  select 'debt:'||d.id||':'||d.due_date,'debt',d.id,'Vence deuda · '||d.description,d.due_date,d.currency,
   greatest(d.original_amount-coalesce((select sum(p.principal_amount) from public.debt_payments p where p.user_id=auth.uid() and p.debt_id=d.id and not p.is_voided),0),0)
  from public.debts d where d.user_id=auth.uid() and d.status in ('active','overdue') and d.due_date is not null
  union all
  select 'installment:'||i.id||':'||i.due_date,'installment',i.debt_id,'Cuota '||i.number||' · '||d.description,i.due_date,i.currency,
   greatest(i.amount-coalesce((select sum(p.principal_amount+p.interest_amount+p.fee_amount)
    from public.debt_installment_payments x join public.debt_payments p on p.id=x.payment_id
     and p.user_id=auth.uid() and p.debt_id=i.debt_id and p.currency=i.currency and not p.is_voided
    where x.user_id=auth.uid() and x.installment_id=i.id),0),0)
  from public.debt_installments i join public.debts d on d.id=i.debt_id and d.user_id=auth.uid()
  where i.user_id=auth.uid() and not i.is_archived and not i.is_voided and d.status in ('active','overdue')
  union all
  select 'receivable:'||l.id||':'||l.due_date,'receivable',l.id,'Cobrar a '||l.borrower_name,l.due_date,l.currency,
   greatest(l.principal_amount-coalesce((select sum(coalesce(p.applied_principal_amount,p.principal_amount)) from public.receivable_loan_payments p where p.user_id=auth.uid() and p.loan_id=l.id and not p.is_voided),0),0)
  from public.receivable_loans l where l.user_id=auth.uid() and not l.is_voided and l.due_date is not null
  union all
  select 'service:'||r.id||':'||m.first,'service',r.id,'Servicio · '||r.name,d.day,r.currency,case when r.tracking_type='variable' then null else r.amount end
  from public.recurring_expenses r cross join months m cross join lateral(select m.first+(least(r.due_day,extract(day from m.first+interval '1 month - 1 day')::int)-1) as day)d
  where r.user_id=auth.uid() and r.is_active and d.day>=r.starts_on and (r.ends_on is null or d.day<=r.ends_on)
   and not exists(select 1 from public.recurring_expense_payments p where p.user_id=auth.uid() and p.recurring_expense_id=r.id and p.period=m.first)
 ), visible as(select * from items i where i.kind=any(prefs.reminder_kinds) and (amount is null or amount>0)
  and due_date between case when prefs.include_overdue then p_today-30 else p_today end and p_today+prefs.reminder_days
  and not exists(select 1 from public.app_reminder_dismissals d where d.user_id=auth.uid() and d.reminder_key=i.key)
  order by due_date,key limit 200)
 select coalesce(jsonb_agg(to_jsonb(v) order by due_date,key),'[]') into result from visible v;
 return result;
end $f$;
