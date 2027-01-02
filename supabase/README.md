# قاعدة بيانات المضمّر

## ترتيب الملفات
| # | الملف | الإنتاج (1 يناير 2027) |
|---|---|---|
| 1 | `migrations/20270101104522_core.sql` | مطبق ومسجل |
| 2 | `migrations/20270101104645_operations.sql` | مطبق ومسجل |
| 3 | `migrations/20270101114924_assignment_farm_fk.sql` | مطبق ومسجل |
| 4 | `migrations/20270101145300_modules.sql` | مطبق ومسجل. لا تشغله مرة ثانية |
| 5 | `migrations/20270101194851_audit_hardening.sql` | مطبق ومسجل |
| 6 | `migrations/20270102053929_chat.sql` | مطبق ومسجل |

## خطوات تطبيق التصحيح
1. نسخة احتياطية.
2. `ops/01_preflight.sql`: كل سطر لازم يكون `ok = true`.
3. `ops/02_register_modules.sql`: يسجل الملف رقم 4، وما يغير أي جدول.
4. `migrations/20270101194851_audit_hardening.sql` دفعة وحدة. أي خطأ يتراجع عن الكل.
5. نشر نسخة التطبيق المطابقة مباشرة.

ما في ملف تراجع بعد نجاح الخطوة 4. قبل نجاحها التراجع تلقائي.

## الاختبارات
`tests/run_local.sh <db>` ثم `tests/role_matrix.py <db>` و`tests/stock_concurrency.py <db>` و`tests/migration_safety.sh`. على Postgres محلي بس، لا تشغلها على الإنتاج.

## الصلاحيات الفعلية (مقاسة على القاعدة)
R قراءة، C إضافة، U تعديل، D حذف، – ممنوع. هذا الافتراضي قبل تخصيص المالك. الشروط الإضافية (مثل حذف الحركة خلال يوم) مكتوبة في ملف التصحيح.

| الجدول | المالك | العائلة | المضمّر | العامل | البيطري | غريب |
|---|---|---|---|---|---|---|
| `camels` | RCUD | RCU | R | R | R | – |
| `photos` | RCD | RCD | RC | R | RC | – |
| `camel_weights` | RCUD | RCUD | RCUD | R | RCUD | – |
| `camel_measures` | RCUD | RCUD | RCUD | R | RCUD | – |
| `camel_notes` | RCUD | RCUD | RCUD | – | RCUD | – |
| `races` | RCUD | RCUD | RCUD | R | R | – |
| `training_programs` | RCUD | RCUD | RCUD | R | R | – |
| `training_sessions` | RCUD | RCUD | RCUD | R | R | – |
| `health_reports` | RCUD | RCU | RCU | – | RCUD | – |
| `treatments` | R | R | R | R | RCUD | – |
| `treatment_logs` | RCUD | RCUD | RCUD | RCUD | R | – |
| `treatment_assignments` | RCUD | RCUD | RCUD | R | R | – |
| `medical_records` | RCUD | RCUD | RCUD | – | RCUD | – |
| `medical_records (تشخيص)` | R | R | R | – | RCUD | – |
| `medical_records (عملية)` | R | R | R | – | RCUD | – |
| `medical_records (قرار السباق)` | R | R | R | – | RCUD | – |
| `medications` | R | R | R | R | RCUD | – |
| `medication_logs` | RCUD | RCUD | RCUD | RCUD | R | – |
| `workers` | RCUD | RCUD | RCUD | R | R | – |
| `worker_files` | RCUD | RCUD | – | – | – | – |
| `worker_pay` | RCUD | RCUD | – | – | – | – |
| `attendance` | RCUD | RCUD | – | – | – | – |
| `tasks` | RCUD | RCUD | RCUD | R | R | – |
| `task_logs` | RCUD | RCUD | RCUD | RCUD | R | – |
| `week_schedules` | RCUD | RCUD | RCUD | R | R | – |
| `feeding_plans` | RCUD | RCUD | RCUD | R | R | – |
| `feeding_logs` | RCUD | RCUD | RCUD | RCUD | R | – |
| `farm_settings` | RCUD | RCUD | RCUD | R | R | – |
| `inventory_items` | RCUD | RCUD | R | – | – | – |
| `inventory_moves` | RCUD | RCUD | R | – | – | – |
| `expenses` | RCUD | RCUD | – | – | – | – |
| `expenses (راتب)` | RCUD | RCUD | – | – | – | – |
| `farm_members` | R | R | R | R | R | – |
| `farm_invitations` | R | – | – | – | – | – |
| `farm_role_overrides` | R | R | R | R | R | – |
| `subscriptions` | R | – | – | – | – | – |
| `audit_logs` | R | R | – | – | – | – |

الثابتة (ما تتخصص): `data.read` و`farm.update` و`members.manage` و`ownership.transfer` و`subscription.read` و`treatments.approve` (البيطري بس).
