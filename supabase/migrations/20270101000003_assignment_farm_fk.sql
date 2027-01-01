-- ربط مسؤول الدواء بالعزبة، عشان تنحذف سجلاته معها
alter table public.treatment_assignments add constraint treatment_assignments_farm_fk foreign key (farm_id) references public.farms(id) on delete cascade;
