select * from customers;
select * from transactions;

#список клиентов с непрерывной историей за год
with checks as (
  select
    t.id_client,
    t.id_check,
    t.date_new,
    date_format(t.date_new, '%y-%m-01') as month_start,
    sum(t.sum_payment) as check_amount
  from transactions t
  where t.date_new >= '2015-06-01'
    and t.date_new <  '2016-06-01'
  group by
    t.id_client, t.id_check, t.date_new
),
client_months as (
  select
    id_client,
    count(distinct month_start) as active_months
  from checks
  group by id_client
),
client_metrics as (
  select
    id_client,
    count(*) as ops_cnt,
    sum(check_amount) as spend_total,
    avg(check_amount) as avg_check,
    sum(check_amount) / 12 as avg_spend_per_month
  from checks
  group by id_client
)
select
  cm.id_client,
  c.gender,
  c.age,
  m.ops_cnt,
  round(m.spend_total, 2) as spend_total,
  round(m.avg_check, 2) as avg_check,
  round(m.avg_spend_per_month, 2) as avg_spend_per_month
from client_months cm
join client_metrics m
  on m.id_client = cm.id_client
left join customers c
  on c.id_client = cm.id_client
where cm.active_months = 12
order by m.spend_total desc;



#средний чек в месяц + кол-во операций + кол-во активных клиентов
with checks as (
  select
    t.id_client,
    t.id_check,
    t.date_new,
    date_format(t.date_new, '%y-%m-01') as month_start,
    sum(t.sum_payment) as check_amount
  from transactions t
  where t.date_new >= '2015-06-01'
    and t.date_new <  '2016-06-01'
  group by
    t.id_client, t.id_check, t.date_new
)
select
  month_start,
  round(avg(check_amount), 2) as avg_check_in_month,
  count(*) as ops_total_in_month,
  count(distinct id_client) as clients_active_in_month,
  round(count(*) * 1.0 / count(distinct id_client), 2) as avg_ops_per_active_client
from checks
group by month_start
order by month_start;

#доля от общего кол-ва операций за год + доля суммы за год (по месяцам)
with checks as (
  select
    t.id_client,
    t.id_check,
    t.date_new,
    date_format(t.date_new, '%y-%m-01') as month_start,
    sum(t.sum_payment) as check_amount
  from transactions t
  where t.date_new >= '2015-06-01'
    and t.date_new <  '2016-06-01'
  group by
    t.id_client, t.id_check, t.date_new
),
monthly as (
  select
    month_start,
    count(*) as ops_total,
    sum(check_amount) as spend_total
  from checks
  group by month_start
),
totals as (
  select
    sum(ops_total) as ops_year_total,
    sum(spend_total) as spend_year_total
  from monthly
)
select
  m.month_start,
  m.ops_total,
  round(100.0 * m.ops_total / t.ops_year_total, 2) as ops_share_year_pct,
  round(m.spend_total, 2) as spend_total,
  round(100.0 * m.spend_total / t.spend_year_total, 2) as spend_share_year_pct
from monthly m
cross join totals t
order by m.month_start;


#% соотношение m/f/na по месяцам + их доля затрат
with checks as (
  select
    t.id_client,
    t.id_check,
    t.date_new,
    date_format(t.date_new, '%y-%m-01') as month_start,
    sum(t.sum_payment) as check_amount
  from transactions t
  where t.date_new >= '2015-06-01'
    and t.date_new <  '2016-06-01'
  group by
    t.id_client, t.id_check, t.date_new
),
checks_gender as (
  select
    ch.*,
    case
      when lower(c.gender) = 'm' then 'm'
      when lower(c.gender) = 'f' then 'f'
      else 'na'
    end as gender_grp
  from checks ch
  left join customers c
    on c.id_client = ch.id_client
),
month_totals as (
  select
    month_start,
    count(distinct id_client) as clients_total,
    sum(check_amount) as spend_total
  from checks_gender
  group by month_start
)
select
  g.month_start,
  g.gender_grp,
  count(distinct g.id_client) as clients_cnt,
  round(100.0 * count(distinct g.id_client) / mt.clients_total, 2) as clients_share_pct,
  round(sum(g.check_amount), 2) as spend_sum,
  round(100.0 * sum(g.check_amount) / mt.spend_total, 2) as spend_share_pct
from checks_gender g
join month_totals mt
  on mt.month_start = g.month_start
group by
  g.month_start, g.gender_grp, mt.clients_total, mt.spend_total
order by
  g.month_start, g.gender_grp;


#возрастные группы шаг 10 лет
#за весь период: сумма и кол-во операций + доли
with checks as (
  select
    t.id_client,
    t.id_check,
    t.date_new,
    sum(t.sum_payment) as check_amount
  from transactions t
  where t.date_new >= '2015-06-01'
    and t.date_new <  '2016-06-01'
  group by
    t.id_client, t.id_check, t.date_new
),
checks_age as (
  select
    ch.*,
    case
      when c.age is null or c.age < 0 then 'unknown'
      when c.age >= 100 then '90+'
      else concat(floor(c.age / 10) * 10, '-', floor(c.age / 10) * 10 + 9)
    end as age_group
  from checks ch
  left join customers c
    on c.id_client = ch.id_client
),
totals as (
  select
    count(*) as ops_total_all,
    sum(check_amount) as spend_total_all
  from checks_age
)
select
  a.age_group,
  count(*) as ops_total,
  round(sum(a.check_amount), 2) as spend_total,
  count(distinct a.id_client) as clients_cnt,
  round(avg(a.check_amount), 2) as avg_check,
  round(100.0 * count(*) / t.ops_total_all, 2) as ops_share_year_pct,
  round(100.0 * sum(a.check_amount) / t.spend_total_all, 2) as spend_share_year_pct
from checks_age a
cross join totals t
group by
  a.age_group, t.ops_total_all, t.spend_total_all
order by
  case
    when a.age_group = 'unknown' then 999
    when a.age_group = '90+' then 90
    else cast(substring_index(a.age_group, '-', 1) as unsigned)
  end;


#поквартально: средние показатели и %
with checks as (
  select
    t.id_client,
    t.id_check,
    t.date_new,
    concat(year(t.date_new), '-q', quarter(t.date_new)) as year_quarter,
    sum(t.sum_payment) as check_amount
  from transactions t
  where t.date_new >= '2015-06-01'
    and t.date_new <  '2016-06-01'
  group by
    t.id_client, t.id_check, t.date_new
),
checks_age as (
  select
    ch.*,
    case
      when c.age is null or c.age < 0 then 'unknown'
      when c.age >= 100 then '90+'
      else concat(floor(c.age / 10) * 10, '-', floor(c.age / 10) * 10 + 9)
    end as age_group
  from checks ch
  left join customers c
    on c.id_client = ch.id_client
),
q_totals as (
  select
    year_quarter,
    count(*) as ops_total_q,
    sum(check_amount) as spend_total_q
  from checks_age
  group by year_quarter
)
select
  a.year_quarter,
  a.age_group,
  count(*) as ops_total,
  round(sum(a.check_amount), 2) as spend_total,
  count(distinct a.id_client) as clients_cnt,
  round(avg(a.check_amount), 2) as avg_check,
  round(count(*) * 1.0 / count(distinct a.id_client), 2) as avg_ops_per_client,
  round(sum(a.check_amount) * 1.0 / count(distinct a.id_client), 2) as avg_spend_per_client,
  round(100.0 * count(*) / qt.ops_total_q, 2) as ops_share_q_pct,
  round(100.0 * sum(a.check_amount) / qt.spend_total_q, 2) as spend_share_q_pct
from checks_age a
join q_totals qt
  on qt.year_quarter = a.year_quarter
group by
  a.year_quarter, a.age_group, qt.ops_total_q, qt.spend_total_q
order by
  a.year_quarter,
  case
    when a.age_group = 'unknown' then 999
    when a.age_group = '90+' then 90
    else cast(substring_index(a.age_group, '-', 1) as unsigned)
  end;
