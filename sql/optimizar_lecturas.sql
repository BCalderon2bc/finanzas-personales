-- Ejecutar completo en SQL Editor de Supabase antes de instalar los archivos Dart.
begin;
-- 01_lecturas_optimizadas.sql
-- Optimización de lectura. No cambia movimientos, permisos de tablas ni reglas de pago.
-- PostgreSQL 17; basado en el diagnóstico del proyecto. Ejecutar antes del código Dart.
create or replace view public.app_finance_ledger_v1
with (security_invoker=true) as
select 'native:'||t.id as row_key, t.user_id, t.account_id as account_id,
 t.destination_account_id as destination_account_id, t.transaction_type as transaction_type,
 t.amount as amount, t.currency as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.transaction_date as transaction_date,
 t.created_at as created_at, t.description as description, t.reference as reference,
 t.expense_kind as expense_kind, 'transactions/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type',t.transaction_type,'amount',t.amount,
   'currency',t.currency,'transaction_date',t.transaction_date,'description',t.description
   ) as payload
 from public.transactions t
 where t.user_id=auth.uid() and (not exists(select 1 from public.debt_payments p where p.user_id=auth.uid() and p.linked_transaction_id=t.id and not p.is_voided))
union all
select 'fx:'||t.id as row_key, t.user_id, t.account_id as account_id,
 t.destination_account_id as destination_account_id, 'transfer'::text as transaction_type,
 t.amount as amount, t.currency as currency, t.destination_amount as destination_amount,
 t.destination_currency as destination_currency, t.transaction_date as transaction_date,
 t.created_at as created_at, t.description as description, t.reference as reference,
 null::text as expense_kind, (case when t.uses_transaction_receipts then 'transactions/' else 'app_fx_transfers/' end)||t.id as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type','transfer'::text,'amount',t.amount,
   'currency',t.currency,'transaction_date',t.transaction_date,'description',t.description
   ,'source','fx_transfer') as payload
 from public.app_fx_transfers t
 where t.user_id=auth.uid() and (true)
union all
select 'card-payment:'||t.id as row_key, t.user_id, t.account_id as account_id,
 null::uuid as destination_account_id, 'card_payment'::text as transaction_type,
 coalesce(t.account_debit_amount,t.amount) as amount, coalesce(t.account_debit_currency,t.currency) as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.transaction_date as transaction_date,
 t.created_at as created_at, 'Pago de tarjeta: '||(coalesce(nullif(trim(b.name),''),'Banco sin asignar') || case when length(regexp_replace(coalesce(c.card_reference,''),'[^0-9]','','g'))>=4 then ' · ••'||right(regexp_replace(c.card_reference,'[^0-9]','','g'),4) else '' end) as description, t.reference as reference,
 null::text as expense_kind, 'credit_card_transactions/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type','card_payment'::text,'amount',coalesce(t.account_debit_amount,t.amount),
   'currency',coalesce(t.account_debit_currency,t.currency),'transaction_date',t.transaction_date,'description','Pago de tarjeta: '||(coalesce(nullif(trim(b.name),''),'Banco sin asignar') || case when length(regexp_replace(coalesce(c.card_reference,''),'[^0-9]','','g'))>=4 then ' · ••'||right(regexp_replace(c.card_reference,'[^0-9]','','g'),4) else '' end)
   ,'source','credit_card_payment','card_amount',t.amount,'card_currency',t.currency) as payload
 from public.credit_card_transactions t left join public.credit_cards c on c.id=t.credit_card_id and c.user_id=auth.uid() left join public.financial_institutions b on b.id=c.institution_id
 where t.user_id=auth.uid() and (t.transaction_type='payment' and not t.is_voided)
union all
select 'debt-payment:'||t.id as row_key, t.user_id, t.account_id as account_id,
 null::uuid as destination_account_id, 'debt_payment'::text as transaction_type,
 t.principal_amount+t.interest_amount+t.fee_amount as amount, t.currency as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.payment_date as transaction_date,
 t.created_at as created_at, case when coalesce(d.description,'')='' then 'Abono de deuda' else 'Abono de deuda: '||d.description end as description, t.reference as reference,
 null::text as expense_kind, 'debt_payments/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type','debt_payment'::text,'amount',t.principal_amount+t.interest_amount+t.fee_amount,
   'currency',t.currency,'transaction_date',t.payment_date,'description',case when coalesce(d.description,'')='' then 'Abono de deuda' else 'Abono de deuda: '||d.description end
   ,'source','debt_payment','transaction_date',t.payment_date) as payload
 from public.debt_payments t join public.debts d on d.id=t.debt_id and d.user_id=auth.uid()
 where t.user_id=auth.uid() and (not t.is_voided and t.account_id is not null)
union all
select 'cash-deposit:'||t.id as row_key, t.user_id, t.cash_advance_account_id as account_id,
 null::uuid as destination_account_id, 'deposit'::text as transaction_type,
 t.amount-coalesce(t.cash_advance_fee,0) as amount, t.currency as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.transaction_date as transaction_date,
 t.created_at as created_at, case when t.description is null then 'Efectivo recibido de tarjeta' else 'Efectivo recibido de tarjeta · '||t.description end as description, t.reference as reference,
 null::text as expense_kind, 'transactions/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.cash_advance_account_id,'transaction_type','deposit'::text,'amount',t.amount-coalesce(t.cash_advance_fee,0),
   'currency',t.currency,'transaction_date',t.transaction_date,'description',case when t.description is null then 'Efectivo recibido de tarjeta' else 'Efectivo recibido de tarjeta · '||t.description end
   ,'source','card_cash_advance_deposit') as payload
 from public.credit_card_transactions t
 where t.user_id=auth.uid() and (t.charge_kind='cash_advance' and not t.is_voided and t.cash_advance_account_id is not null)
union all
select 'receivable:loan:'||t.id as row_key, t.user_id, t.account_id as account_id,
 null::uuid as destination_account_id, 'withdrawal'::text as transaction_type,
 t.principal_amount as amount, t.currency as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.loan_date as transaction_date,
 t.created_at as created_at, 'Dinero prestado a '||t.borrower_name as description, t.reference as reference,
 null::text as expense_kind, 'receivable_loans/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type','withdrawal'::text,'amount',t.principal_amount,
   'currency',t.currency,'transaction_date',t.loan_date,'description','Dinero prestado a '||t.borrower_name
   ,'source','receivable_loan','id','receivable:loan:'||t.id,'loan_id',t.id,'category_id',null,'destination_account_id',null) as payload
 from public.receivable_loans t
 where t.user_id=auth.uid() and (not t.is_voided and not t.is_historical and not t.is_sale_receivable and t.credit_card_id is null and t.account_id is not null)
union all
select 'receivable:payment:'||t.id||':principal_amount' as row_key, t.user_id, t.account_id as account_id,
 null::uuid as destination_account_id, 'deposit'::text as transaction_type,
 coalesce(t.account_amount,(case when l.currency=t.currency or coalesce(t.exchange_rate,l.exchange_rate) is null or coalesce(t.exchange_rate,l.exchange_rate)<=0 then t.principal_amount when l.currency='NIO' and t.currency='USD' then round(t.principal_amount/coalesce(t.exchange_rate,l.exchange_rate),6) when l.currency='USD' and t.currency='NIO' then round(t.principal_amount*coalesce(t.exchange_rate,l.exchange_rate),6) else t.principal_amount end)) as amount, t.currency as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.payment_date as transaction_date,
 t.created_at as created_at, 'Capital devuelto por '||l.borrower_name as description, t.reference as reference,
 null::text as expense_kind, 'receivable_loan_payments/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type','deposit'::text,'amount',coalesce(t.account_amount,(case when l.currency=t.currency or coalesce(t.exchange_rate,l.exchange_rate) is null or coalesce(t.exchange_rate,l.exchange_rate)<=0 then t.principal_amount when l.currency='NIO' and t.currency='USD' then round(t.principal_amount/coalesce(t.exchange_rate,l.exchange_rate),6) when l.currency='USD' and t.currency='NIO' then round(t.principal_amount*coalesce(t.exchange_rate,l.exchange_rate),6) else t.principal_amount end)),
   'currency',t.currency,'transaction_date',t.payment_date,'description','Capital devuelto por '||l.borrower_name
   ,'source','receivable_loan','id','receivable:payment:'||t.id||':principal_amount','loan_id',l.id,'category_id',null,'destination_account_id',null,'exchange_rate',coalesce(t.exchange_rate,l.exchange_rate),'payment_total',t.principal_amount+t.interest_amount) as payload
 from public.receivable_loan_payments t join public.receivable_loans l on l.id=t.loan_id and l.user_id=auth.uid()
 where t.user_id=auth.uid() and (not t.is_voided and not l.is_voided and t.principal_amount<>0)
union all
select 'receivable:payment:'||t.id||':interest_amount' as row_key, t.user_id, t.account_id as account_id,
 null::uuid as destination_account_id, 'income'::text as transaction_type,
 case when l.currency=t.currency or coalesce(t.exchange_rate,l.exchange_rate) is null or coalesce(t.exchange_rate,l.exchange_rate)<=0 then t.interest_amount when l.currency='NIO' and t.currency='USD' then round(t.interest_amount/coalesce(t.exchange_rate,l.exchange_rate),6) when l.currency='USD' and t.currency='NIO' then round(t.interest_amount*coalesce(t.exchange_rate,l.exchange_rate),6) else t.interest_amount end as amount, t.currency as currency, null::numeric as destination_amount,
 null::text as destination_currency, t.payment_date as transaction_date,
 t.created_at as created_at, 'Intereses cobrados a '||l.borrower_name as description, t.reference as reference,
 null::text as expense_kind, 'receivable_loan_payments/' || t.id::text as receipt_folder,
 to_jsonb(t) || jsonb_build_object(
   'account_id',t.account_id,'transaction_type','income'::text,'amount',case when l.currency=t.currency or coalesce(t.exchange_rate,l.exchange_rate) is null or coalesce(t.exchange_rate,l.exchange_rate)<=0 then t.interest_amount when l.currency='NIO' and t.currency='USD' then round(t.interest_amount/coalesce(t.exchange_rate,l.exchange_rate),6) when l.currency='USD' and t.currency='NIO' then round(t.interest_amount*coalesce(t.exchange_rate,l.exchange_rate),6) else t.interest_amount end,
   'currency',t.currency,'transaction_date',t.payment_date,'description','Intereses cobrados a '||l.borrower_name
   ,'source','receivable_loan','id','receivable:payment:'||t.id||':interest_amount','loan_id',l.id,'category_id',null,'destination_account_id',null,'exchange_rate',coalesce(t.exchange_rate,l.exchange_rate),'payment_total',t.principal_amount+t.interest_amount) as payload
 from public.receivable_loan_payments t join public.receivable_loans l on l.id=t.loan_id and l.user_id=auth.uid()
 where t.user_id=auth.uid() and (not t.is_voided and not l.is_voided and t.interest_amount<>0);
revoke all on public.app_finance_ledger_v1 from public, anon;
grant select on public.app_finance_ledger_v1 to authenticated;

create or replace function public.app_account_balances_v1()
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if exists(select 1 from public.app_finance_ledger_v1 where transaction_type='adjustment') then
  raise exception 'Hay ajustes registrados. Debemos definir su efecto antes de calcular el saldo.';
 end if;
 if exists(select 1 from public.app_finance_ledger_v1 l left join public.accounts a on a.id=l.account_id and a.user_id=auth.uid()
   where l.transaction_type not in ('card_payment','debt_payment') and (a.id is null or l.currency<>a.currency)) then
  raise exception 'Un movimiento no coincide con la moneda de su cuenta.';
 end if;
 if exists(select 1 from public.app_finance_ledger_v1 l left join public.accounts a on a.id=l.destination_account_id and a.user_id=auth.uid()
   where l.transaction_type='transfer' and (a.id is null or a.currency<>coalesce(l.destination_currency,l.currency))) then
  raise exception 'Una transferencia no coincide con su cuenta de destino.';
 end if;
 if exists(select 1 from public.app_finance_ledger_v1 l join public.accounts a on a.id=l.account_id and a.user_id=auth.uid()
   where l.transaction_type in ('card_payment','debt_payment') and l.currency<>a.currency) then
  raise exception 'La moneda del pago no coincide con la cuenta.';
 end if;
 return (with changes as (
   select account_id, sum(case when transaction_type in ('income','deposit') then amount
     when transaction_type in ('expense','withdrawal','transfer','card_payment','debt_payment') then -amount else 0 end) as amount
   from public.app_finance_ledger_v1 group by account_id
   union all
   select destination_account_id,sum(coalesce(destination_amount,amount))
   from public.app_finance_ledger_v1 where transaction_type='transfer' group by destination_account_id
 ), totals as (select account_id,sum(amount) as amount from changes group by account_id)
 select coalesce(jsonb_agg(jsonb_build_object('account_id',a.id,'balance',(a.opening_balance+coalesce(t.amount,0))::text)), '[]'::jsonb)
 from public.accounts a left join totals t on t.account_id=a.id where a.user_id=auth.uid());
end $f$;

create or replace function public.app_account_period_v1(p_from timestamptz,p_until timestamptz)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if p_from is null or p_until is null or p_until<p_from then raise exception 'Rango inválido.'; end if;
 return (select coalesce(jsonb_agg(payload order by transaction_date,created_at,row_key),'[]'::jsonb)
  from public.app_finance_ledger_v1 where transaction_date>=p_from and transaction_date<p_until
   and transaction_type not in ('card_payment','debt_payment'));
end $f$;

create or replace function public.app_finance_receipts_v1(p_folder text,p_card_payment uuid default null)
returns bigint language sql stable security invoker set search_path='' as $f$
 select coalesce((select sum(total) from public.receipt_counts('movement-receipts',array[p_folder])),0)::bigint
  + case when p_card_payment is null then 0 else coalesce((select sum(total) from public.hold_receipt_counts(array[p_card_payment])),0)::bigint end;
$f$;

create or replace function public.app_movement_page_v1(
 p_limit integer default 25,p_cursor jsonb default null,p_type text default 'all',
 p_account uuid default null,p_from timestamptz default null,p_until timestamptz default null,
 p_query text default '',p_receipts text default 'all',p_offset_minutes integer default -360)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if p_limit is null or p_limit<1 or p_limit>200 or p_offset_minutes is null or abs(p_offset_minutes)>840
  or length(coalesce(p_query,''))>1000 or p_receipts not in ('all','with','without')
  or p_type not in ('all','income','expense','insurance','transfer','deposit','withdrawal','card_payment','debt_payment','adjustment')
  then raise exception 'Filtros inválidos.'; end if;
 return (with visible_files as materialized (
  select split_part(o.name,'/',1)||'/'||split_part(o.name,'/',2) as folder,count(*) as total
  from storage.objects o where p_receipts<>'all' and o.bucket_id='movement-receipts'
  group by split_part(o.name,'/',1),split_part(o.name,'/',2)
 ), hold_files as materialized (
  select h.transaction_id,sum(f.total) as total from visible_files f
  join public.credit_card_holds h on f.folder='credit_card_holds/'||h.id
  where h.user_id=auth.uid() and h.status='processed' group by h.transaction_id
 ), candidates as (
  select l.*, ((l.transaction_date at time zone 'UTC')+make_interval(mins=>p_offset_minutes))::date as sort_day,
   l.payload->>'id' as sort_id,coalesce(l.payload->>'source','null') as sort_source
  from public.app_finance_ledger_v1 l
  where (p_type='all' or case when p_type='insurance' then l.expense_kind='card_insurance' else l.transaction_type=p_type end)
   and (p_account is null or l.account_id=p_account or (l.transaction_type='transfer' and l.destination_account_id=p_account))
   and (p_from is null or l.transaction_date>=p_from) and (p_until is null or l.transaction_date<p_until)
   and (coalesce(trim(p_query),'')='' or strpos(lower(coalesce(l.description,'')),lower(trim(p_query)))>0 or strpos(lower(coalesce(l.reference,'')),lower(trim(p_query)))>0)
 ), selected as (
  select c.* from candidates c
  where (p_cursor is null or (c.sort_day,c.created_at,c.sort_id,c.sort_source,c.row_key)<((p_cursor->>'day')::date,(p_cursor->>'created')::timestamptz,p_cursor->>'id',p_cursor->>'source',p_cursor->>'key'))
   and case when p_receipts='all' then true else
    (coalesce((select f.total from visible_files f where f.folder=c.receipt_folder),0)
      +coalesce((select h.total from hold_files h where h.transaction_id=case when c.transaction_type='card_payment' then (c.payload->>'id')::uuid end),0)>0)=(p_receipts='with') end
  order by sort_day desc,created_at desc,sort_id desc,sort_source desc,row_key desc limit p_limit+1
 ), numbered as (select s.*,row_number() over(order by sort_day desc,created_at desc,sort_id desc,sort_source desc,row_key desc) as rn from selected s)
 select jsonb_build_object('has_more',count(*)>p_limit,'rows',coalesce(jsonb_agg(
   payload || jsonb_build_object('receipt_count',public.app_finance_receipts_v1(receipt_folder,case when transaction_type='card_payment' then (payload->>'id')::uuid end),
    '_cursor',jsonb_build_object('day',sort_day,'created',created_at,'id',sort_id,'source',sort_source,'key',row_key,'offset',p_offset_minutes)) order by rn) filter(where rn<=p_limit),'[]'::jsonb))
 from numbered);
end $f$;

create index if not exists perf_debt_payments_owner_date_v1 on public.debt_payments(user_id,payment_date desc,id) where not is_voided;
create index if not exists perf_receivable_payments_owner_date_v1 on public.receivable_loan_payments(user_id,payment_date desc,id) where not is_voided;
create index if not exists perf_card_cash_deposits_owner_date_v1 on public.credit_card_transactions(user_id,transaction_date desc,id) where not is_voided and charge_kind='cash_advance' and cash_advance_account_id is not null;

revoke all on function public.app_account_balances_v1() from public,anon;
revoke all on function public.app_account_period_v1(timestamptz,timestamptz) from public,anon;
revoke all on function public.app_finance_receipts_v1(text,uuid) from public,anon;
revoke all on function public.app_movement_page_v1(integer,jsonb,text,uuid,timestamptz,timestamptz,text,text,integer) from public,anon;
grant execute on function public.app_account_balances_v1() to authenticated;
grant execute on function public.app_account_period_v1(timestamptz,timestamptz) to authenticated;
grant execute on function public.app_finance_receipts_v1(text,uuid) to authenticated;
grant execute on function public.app_movement_page_v1(integer,jsonb,text,uuid,timestamptz,timestamptz,text,text,integer) to authenticated;

-- 02_resumenes_dashboard.sql
-- Filas reales del intervalo solicitado + saldos históricos agrupados.
-- Los registros agrupados están fuera del intervalo y nunca se listan como compras.
create or replace function public.app_card_rows_compact_v1(p_from timestamptz default null,p_until timestamptz default null)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if (p_from is null)<>(p_until is null) or p_until<p_from then raise exception 'Rango inválido.'; end if;
 return (with detailed as (
  select to_jsonb(t) as payload from public.credit_card_transactions t
  where t.user_id=auth.uid() and not t.is_voided and p_from is not null
   and t.transaction_date>=p_from and t.transaction_date<p_until
 ), totals as (
  select credit_card_id,currency,transaction_type,charge_kind,excludes_from_limit,is_receivable_funding,
   sum(amount) as amount,sum(coalesce(cash_advance_fee,0)) as cash_advance_fee
  from public.credit_card_transactions where user_id=auth.uid() and not is_voided
   and (p_from is null or transaction_date<p_from or transaction_date>=p_until)
  group by credit_card_id,currency,transaction_type,charge_kind,excludes_from_limit,is_receivable_funding
 ), all_rows as (
  select payload from detailed union all
  select jsonb_build_object('id','summary:'||row_number() over(),
   'credit_card_id',credit_card_id,'currency',currency,'transaction_type',transaction_type,
   'charge_kind',charge_kind,'excludes_from_limit',excludes_from_limit,
   'is_receivable_funding',is_receivable_funding,'amount',amount,'cash_advance_fee',cash_advance_fee,
   'transaction_date',coalesce(p_from-interval '1 day','1900-01-01'::timestamptz),
   'is_voided',false,'_summary',true) from totals
 ) select coalesce(jsonb_agg(payload),'[]'::jsonb) from all_rows);
end $f$;

create or replace function public.app_debt_rows_compact_v1(p_from timestamptz,p_until timestamptz)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if p_from is null or p_until is null or p_until<p_from then raise exception 'Rango inválido.'; end if;
 return (with all_rows as (
  select to_jsonb(t) as payload from public.debt_payments t where t.user_id=auth.uid() and not t.is_voided
   and t.payment_date>=p_from and t.payment_date<p_until
  union all
  select jsonb_build_object('id','summary:'||debt_id,'debt_id',debt_id,'currency',currency,
   'principal_amount',sum(principal_amount),'interest_amount',0,'fee_amount',0,'insurance_amount',0,
   'account_id',null,'payment_date',p_from-interval '1 day','is_voided',false,'_summary',true)
  from public.debt_payments where user_id=auth.uid() and not is_voided
   and (payment_date<p_from or payment_date>=p_until) group by debt_id,currency
 ) select coalesce(jsonb_agg(payload),'[]'::jsonb) from all_rows);
end $f$;

create or replace function public.app_dashboard_budgets_v1(p_from date,p_until date,p_offset_minutes integer default -360)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if p_from is null or p_until is null or p_until<p_from or p_offset_minutes is null or abs(p_offset_minutes)>840 then raise exception 'Rango inválido.'; end if;
 return (with selected as (
  select b.*,coalesce(b.start_date,b.month) as first_day,
   coalesce(b.end_date,(date_trunc('month',coalesce(b.start_date,b.month))+interval '1 month - 1 day')::date) as last_day
  from public.budgets b where b.user_id=auth.uid()
   and coalesce(b.start_date,b.month)<=p_until
   and coalesce(b.end_date,(date_trunc('month',coalesce(b.start_date,b.month))+interval '1 month - 1 day')::date)>=p_from
 ), expenses as (
  select (l.payload->>'category_id')::uuid as category_id,l.currency,l.amount,l.transaction_date
  from public.app_finance_ledger_v1 l where l.transaction_type='expense'
  union all
  select t.category_id,t.currency,case when t.transaction_type='refund' then -t.amount else t.amount end,t.transaction_date
  from public.credit_card_transactions t where t.user_id=auth.uid() and not t.is_voided and not t.is_receivable_funding
   and t.transaction_type in ('purchase','interest','fee','refund')
 ), calculated as (
  select b.id,coalesce(sum(e.amount),0) as spent from selected b left join expenses e
   on e.category_id=b.category_id and e.currency=b.currency
   and e.transaction_date>=((b.first_day::timestamp-make_interval(mins=>p_offset_minutes)) at time zone 'UTC')
   and e.transaction_date<(((b.last_day+1)::timestamp-make_interval(mins=>p_offset_minutes)) at time zone 'UTC')
  group by b.id
 ) select coalesce(jsonb_agg((to_jsonb(b)-'first_day'-'last_day')||jsonb_build_object('spent_amount',c.spent::text)),'[]'::jsonb)
 from selected b join calculated c on c.id=b.id);
end $f$;
revoke all on function public.app_card_rows_compact_v1(timestamptz,timestamptz) from public,anon;
revoke all on function public.app_debt_rows_compact_v1(timestamptz,timestamptz) from public,anon;
revoke all on function public.app_dashboard_budgets_v1(date,date,integer) from public,anon;
grant execute on function public.app_card_rows_compact_v1(timestamptz,timestamptz) to authenticated;
grant execute on function public.app_debt_rows_compact_v1(timestamptz,timestamptz) to authenticated;
grant execute on function public.app_dashboard_budgets_v1(date,date,integer) to authenticated;

-- 03_graficas_por_mes.sql
create or replace function public.app_weekly_rows_v1(p_from timestamptz,p_until timestamptz)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if p_from is null or p_until is null or p_until<=p_from or p_until-p_from>interval '32 days' then raise exception 'Mes inválido.'; end if;
 return jsonb_build_object(
  'transactions',public.app_account_period_v1(p_from,p_until),
  'debt_payments',(select coalesce(jsonb_agg(to_jsonb(p)),'[]'::jsonb) from public.debt_payments p
    where p.user_id=auth.uid() and not p.is_voided and p.account_id is not null and p.payment_date>=p_from and p.payment_date<p_until),
  'card_payments',(select coalesce(jsonb_agg(to_jsonb(t)),'[]'::jsonb) from public.credit_card_transactions t
    where t.user_id=auth.uid() and not t.is_voided and t.transaction_type='payment' and t.account_id is not null and t.transaction_date>=p_from and t.transaction_date<p_until)
 );
end $f$;
revoke all on function public.app_weekly_rows_v1(timestamptz,timestamptz) from public,anon;
grant execute on function public.app_weekly_rows_v1(timestamptz,timestamptz) to authenticated;

-- 04_snapshot_inicio.sql
create or replace function public.app_dashboard_snapshot_v1(
 p_from timestamptz,p_until timestamptz,p_period_from date,p_period_until date,p_offset_minutes integer default -360)
returns jsonb language plpgsql stable security invoker set search_path='' as $f$
begin
 if auth.uid() is null then raise exception 'Inicia sesión nuevamente.'; end if;
 if p_from is null or p_until is null or p_from>=p_until or p_period_from is null or p_period_until is null or p_period_from>p_period_until or p_offset_minutes is null or abs(p_offset_minutes)>840 then
  raise exception 'Revisa el período solicitado.';
 end if;
 return jsonb_build_object('account_balances',public.app_account_balances_v1(),'rows',jsonb_build_array(
  (select coalesce(jsonb_agg(to_jsonb(a)),'[]'::jsonb) from
   (select id,name,account_type,currency,opening_balance,is_active from public.accounts where user_id=auth.uid()) a),
  public.app_account_period_v1(p_from,p_until),
  (select coalesce(jsonb_agg(to_jsonb(c)),'[]'::jsonb) from
   (select id,name,icon,color from public.categories where user_id=auth.uid()) c),
  public.app_dashboard_budgets_v1(p_period_from,p_period_until,p_offset_minutes),
  (select coalesce(jsonb_agg(to_jsonb(d)),'[]'::jsonb) from
   (select id,description,currency,original_amount,status,due_date from public.debts where user_id=auth.uid()) d),
  public.app_debt_rows_compact_v1(p_from,p_until),
  (select coalesce(jsonb_agg(to_jsonb(c)),'[]'::jsonb) from
   (select c.id,c.name,c.currency,c.credit_limit,c.opening_balance,c.opening_balance_nio,c.opening_balance_usd,
     c.limit_exchange_rate,c.is_active,c.card_reference,c.card_tier,c.card_product,
     jsonb_build_object('name',b.name) as financial_institutions
    from public.credit_cards c left join public.financial_institutions b on b.id=c.institution_id where c.user_id=auth.uid()) c),
  public.app_card_rows_compact_v1(p_from,p_until)
 ));
end $f$;
revoke all on function public.app_dashboard_snapshot_v1(timestamptz,timestamptz,date,date,integer) from public,anon;
grant execute on function public.app_dashboard_snapshot_v1(timestamptz,timestamptz,date,date,integer) to authenticated;
notify pgrst,'reload schema';
commit;
