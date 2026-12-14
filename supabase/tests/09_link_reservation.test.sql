begin;
select plan(6);
insert into societies (id,name,sort_order) values ('90000000-0000-0000-0000-000000000009','Reserve',99);
insert into customers (id,name,flat_number,society_id,phone) values
 ('91000000-0000-0000-0000-000000000009','Resident','T1','90000000-0000-0000-0000-000000000009','9899898989');
insert into entries (customer_id,total_amount,entry_date,created_by) values
 ('91000000-0000-0000-0000-000000000009',100,current_date,'00000000-0000-0000-0000-000000000000');
insert into bills (id,customer_id,status,amount,reference) values
 ('92000000-0000-0000-0000-000000000009','91000000-0000-0000-0000-000000000009','sending',100,'RES9'),
 ('93000000-0000-0000-0000-000000000009','91000000-0000-0000-0000-000000000009','sending',100,'RES10');
select tests.as_user('919999900002');
select throws_ok($$select reserve_bill_link(gen_random_uuid(),current_date+30)$$,'42501',null,'service only');
select tests.as_service();
select ok(not reserve_bill_link('92000000-0000-0000-0000-000000000009',current_date-1),'no expired reservations');
select ok(reserve_bill_link('92000000-0000-0000-0000-000000000009',current_date+30),'reserve before POST');
select ok(not reserve_bill_link('92000000-0000-0000-0000-000000000009',current_date+30),'cannot retry uncertain POST');
select ok(not reserve_bill_link('93000000-0000-0000-0000-000000000009',current_date+30),'another batch cannot duplicate');
select record_gateway_payment('RES9','paid-res9',100,current_date);
select ok((select link_pending_since is null and link_status='paid' from bills where reference='RES9'),'late payment resolves reservation');
select tests.reset_role();
select * from finish();
rollback;
