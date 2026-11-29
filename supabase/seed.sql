-- LacakSaji Full Traceability Reset & Seed Data (Phases 1-4 Schema)
-- Keeps TODAY clean for end-to-end testing (SPPG A -> Kurir A -> SDN 1 & SDN 2),
-- while seeding 1-2 day old historical records for BGN Supervisor (B01) & 48h Bank Sampel testing.

begin;

truncate table
  public.alert_resolution_audit_logs,
  public.alert_acknowledgements,
  public.cluster_alerts,
  public.tray_return_logs,
  public.transit_handovers,
  public.ingredient_logs,
  public.school_allergen_profiles,
  public.plate_waste_logs,
  public.sample_vaults,
  public.school_inspections,
  public.food_batches,
  public.signing_keys,
  public.institution_members,
  public.schools,
  public.sppg_kitchens,
  public.profiles,
  public.official_sppg_registry
cascade;

delete from auth.users
where id not in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '20000000-0000-4000-8000-000000000001',
  '20000000-0000-4000-8000-000000000002',
  '20000000-0000-4000-8000-000000000003',
  '20000000-0000-4000-8000-000000000004',
  '30000000-0000-4000-8000-000000000001',
  '40000000-0000-4000-8000-000000000001'
);

-- 1. Official SPPG Registry (2 claimed + 4 unclaimed sandbox activation codes)
insert into public.official_sppg_registry (
  reg_number,
  activation_pin_hash,
  official_name,
  region_name,
  is_claimed,
  claimed_at
)
values
  ('BGN-PWT-2026-001', extensions.crypt('112233', extensions.gen_salt('bf')), 'SPPG Purwokerto Utara', 'Banyumas, Jawa Tengah', true, now()),
  ('BGN-PWT-2026-002', extensions.crypt('223344', extensions.gen_salt('bf')), 'SPPG Sokaraja', 'Banyumas, Jawa Tengah', true, now()),
  ('BGN-SBX-2026-101', extensions.crypt('101010', extensions.gen_salt('bf')), 'SPPG Banyumas Barat (Sandbox 1)', 'Banyumas, Jawa Tengah', false, null),
  ('BGN-SBX-2026-102', extensions.crypt('202020', extensions.gen_salt('bf')), 'SPPG Kembaran (Sandbox 2)', 'Banyumas, Jawa Tengah', false, null),
  ('BGN-SBX-2026-103', extensions.crypt('303030', extensions.gen_salt('bf')), 'SPPG Ajibarang (Sandbox 3)', 'Banyumas, Jawa Tengah', false, null),
  ('BGN-SBX-2026-104', extensions.crypt('404040', extensions.gen_salt('bf')), 'SPPG Wangon (Sandbox 4)', 'Banyumas, Jawa Tengah', false, null)
on conflict (reg_number) do update
set is_claimed = excluded.is_claimed,
    claimed_at = excluded.claimed_at;

-- 2. Demo Auth Users & Identities (Password: LacakSaji2026!)
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  confirmation_token, recovery_token, email_change_token_new, email_change,
  email_change_token_current, phone_change, phone_change_token, reauthentication_token,
  raw_app_meta_data, raw_user_meta_data, is_super_admin, created_at, updated_at,
  is_sso_user, is_anonymous
)
values
  ('00000000-0000-0000-0000-000000000000', '10000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'dapur.a@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Ibu Ratna (Petugas SPPG Purwokerto Utara)"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-0000-0000-000000000000', '10000000-0000-4000-8000-000000000002', 'authenticated', 'authenticated', 'dapur.b@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Bapak Hendra (Petugas SPPG Sokaraja)"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-0000-0000-000000000000', '20000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'sdn1.pwt@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Ibu Siti (PIC SDN 1 Purwokerto)"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-0000-0000-000000000000', '20000000-0000-4000-8000-000000000002', 'authenticated', 'authenticated', 'sdn2.pwt@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Bapak Agus (PIC SDN 2 Purwokerto)"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-4000-8000-000000000000', '20000000-0000-4000-8000-000000000003', 'authenticated', 'authenticated', 'sdn1.sokaraja@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Ibu Dewi (PIC SDN 1 Sokaraja)"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-4000-8000-000000000000', '20000000-0000-4000-8000-000000000004', 'authenticated', 'authenticated', 'sdn4.pwt@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Bapak Wahyu (PIC SDN 4 Purwokerto)"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-0000-0000-000000000000', '30000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'pengawas.bgn@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Pengawas BGN Wilayah Banyumas"}'::jsonb, false, now(), now(), false, false),
  ('00000000-0000-0000-0000-000000000000', '40000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'kurir.a@lacaksaji.id', extensions.crypt('LacakSaji2026!', extensions.gen_salt('bf')), now(), '', '', '', '', '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"full_name":"Bapak Dedi (Kurir SPPG Purwokerto Utara)"}'::jsonb, false, now(), now(), false, false)
on conflict (id) do update
set instance_id = '00000000-0000-0000-0000-000000000000',
    is_super_admin = false,
    updated_at = now();

insert into auth.identities (id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at)
values
  ('10000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', '{"sub":"10000000-0000-4000-8000-000000000001","email":"dapur.a@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '10000000-0000-4000-8000-000000000001', now(), now(), now()),
  ('10000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002', '{"sub":"10000000-0000-4000-8000-000000000002","email":"dapur.b@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '10000000-0000-4000-8000-000000000002', now(), now(), now()),
  ('20000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', '{"sub":"20000000-0000-4000-8000-000000000001","email":"sdn1.pwt@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '20000000-0000-4000-8000-000000000001', now(), now(), now()),
  ('20000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000002', '{"sub":"20000000-0000-4000-8000-000000000002","email":"sdn2.pwt@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '20000000-0000-4000-8000-000000000002', now(), now(), now()),
  ('20000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000003', '{"sub":"20000000-0000-4000-8000-000000000003","email":"sdn1.sokaraja@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '20000000-0000-4000-8000-000000000003', now(), now(), now()),
  ('20000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000004', '{"sub":"20000000-0000-4000-8000-000000000004","email":"sdn4.pwt@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '20000000-0000-4000-8000-000000000004', now(), now(), now()),
  ('30000000-0000-4000-8000-000000000001', '30000000-0000-4000-8000-000000000001', '{"sub":"30000000-0000-4000-8000-000000000001","email":"pengawas.bgn@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '30000000-0000-4000-8000-000000000001', now(), now(), now()),
  ('40000000-0000-4000-8000-000000000001', '40000000-0000-4000-8000-000000000001', '{"sub":"40000000-0000-4000-8000-000000000001","email":"kurir.a@lacaksaji.id","email_verified":true,"phone_verified":false}'::jsonb, 'email', '40000000-0000-4000-8000-000000000001', now(), now(), now())
on conflict (id) do nothing;

-- 3. Public Profiles
insert into public.profiles (id, role, full_name)
values
  ('10000000-0000-4000-8000-000000000001', 'kitchen', 'Ibu Ratna (Petugas SPPG Purwokerto Utara)'),
  ('10000000-0000-4000-8000-000000000002', 'kitchen', 'Bapak Hendra (Petugas SPPG Sokaraja)'),
  ('20000000-0000-4000-8000-000000000001', 'school', 'Ibu Siti (PIC SDN 1 Purwokerto)'),
  ('20000000-0000-4000-8000-000000000002', 'school', 'Bapak Agus (PIC SDN 2 Purwokerto)'),
  ('20000000-0000-4000-8000-000000000003', 'school', 'Ibu Dewi (PIC SDN 1 Sokaraja)'),
  ('20000000-0000-4000-8000-000000000004', 'school', 'Bapak Wahyu (PIC SDN 4 Purwokerto)'),
  ('30000000-0000-4000-8000-000000000001', 'supervisor', 'Pengawas BGN Wilayah Banyumas'),
  ('40000000-0000-4000-8000-000000000001', 'courier', 'Bapak Dedi (Kurir SPPG Purwokerto Utara)');

-- 4. Two SPPG Kitchens & Active Ed25519 Signing Keys
insert into public.sppg_kitchens (id, owner_user_id, reg_number, invite_code, name, adm4_code, lat, lng, public_key, is_verified)
values
  ('a1000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'BGN-PWT-2026-001', 'SPPG-PWT-01', 'SPPG Purwokerto Utara', '33.02.26.1001', -7.4126, 109.2345, 'C3YKuS6l/aLw84uHmW2ot6vDNXBbaIOeKj0EZ0Mb3u8=', true),
  ('a2000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002', 'BGN-PWT-2026-002', 'SPPG-PWT-02', 'SPPG Sokaraja', '33.02.18.2005', -7.4561, 109.2869, 'MiNAtV+jOhbDyvFtfXl5BheY+RhDD8R94JQy+4HnTrk=', true);

insert into public.signing_keys (key_id, sppg_id, public_key, status, device_label, created_by, created_at)
values
  ('legacy-a1000000', 'a1000000-0000-4000-8000-000000000001', 'C3YKuS6l/aLw84uHmW2ot6vDNXBbaIOeKj0EZ0Mb3u8=', 'active', 'Perangkat Utama SPPG Purwokerto Utara', '10000000-0000-4000-8000-000000000001', now()),
  ('legacy-a2000000', 'a2000000-0000-4000-8000-000000000002', 'MiNAtV+jOhbDyvFtfXl5BheY+RhDD8R94JQy+4HnTrk=', 'active', 'Perangkat Utama SPPG Sokaraja', '10000000-0000-4000-8000-000000000002', now());

-- 5. Four Schools (3 approved + 1 pending awaiting SPPG approval)
insert into public.schools (id, owner_user_id, sppg_id, npsn, name, adm4_code, lat, lng, puskesmas_wa, verification_status)
values
  ('b1000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', '20301901', 'SDN 1 Purwokerto', '33.02.26.1001', -7.4188, 109.2351, '628112800001', 'approved'),
  ('b1000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000002', 'a1000000-0000-4000-8000-000000000001', '20301902', 'SDN 2 Purwokerto', '33.02.26.1003', -7.4215, 109.2402, '628112800002', 'approved'),
  ('b2000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000003', 'a2000000-0000-4000-8000-000000000002', '20302101', 'SDN 1 Sokaraja', '33.02.18.2005', -7.4589, 109.2904, '628112800003', 'approved'),
  ('b1000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000004', 'a1000000-0000-4000-8000-000000000001', '20301904', 'SDN 4 Purwokerto', '33.02.26.1004', -7.4152, 109.2421, '628112800004', 'pending');

-- 6. Institution Members (Multi-PIC Admins + Courier)
insert into public.institution_members (
  institution_type, institution_id, user_id, member_name, member_email, role, is_active, invited_by
)
values
  ('sppg', 'a1000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'Ibu Ratna (Petugas SPPG Purwokerto Utara)', 'dapur.a@lacaksaji.id', 'admin', true, '10000000-0000-4000-8000-000000000001'),
  ('sppg', 'a1000000-0000-4000-8000-000000000001', '40000000-0000-4000-8000-000000000001', 'Bapak Dedi (Kurir SPPG Purwokerto Utara)', 'kurir.a@lacaksaji.id', 'courier', true, '10000000-0000-4000-8000-000000000001'),
  ('sppg', 'a2000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002', 'Bapak Hendra (Petugas SPPG Sokaraja)', 'dapur.b@lacaksaji.id', 'admin', true, '10000000-0000-4000-8000-000000000002'),
  ('school', 'b1000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', 'Ibu Siti (PIC SDN 1 Purwokerto)', 'sdn1.pwt@lacaksaji.id', 'admin', true, '20000000-0000-4000-8000-000000000001'),
  ('school', 'b1000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000002', 'Bapak Agus (PIC SDN 2 Purwokerto)', 'sdn2.pwt@lacaksaji.id', 'admin', true, '20000000-0000-4000-8000-000000000002'),
  ('school', 'b2000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000003', 'Ibu Dewi (PIC SDN 1 Sokaraja)', 'sdn1.sokaraja@lacaksaji.id', 'admin', true, '20000000-0000-4000-8000-000000000003');

-- 7. Sample School Allergen Profile (SDN 1 Purwokerto - privacy-safe counts only)
insert into public.school_allergen_profiles (id, school_id, allergen_tag, student_count, severity_level, handling_note, updated_by)
values
  ('71000000-0000-4000-8000-000000000001', 'b1000000-0000-4000-8000-000000000001', 'telur', 4, 'severe', 'Kelas 2 & Kelas 4', '20000000-0000-4000-8000-000000000001'),
  ('71000000-0000-4000-8000-000000000002', 'b1000000-0000-4000-8000-000000000001', 'kedelai', 2, 'moderate', 'Kelas 3', '20000000-0000-4000-8000-000000000001');

-- 8. Historical Batches (1-2 days ago, leaving TODAY clean for live testing)
insert into public.food_batches (
  id, sppg_id, batch_code, menu_name, portion_count, risk_category,
  sealed_at, timestamp_source, signing_key_id, allergen_tags, packaging_photo_url, signature_b64, created_at
)
values
  (
    'c1000000-0000-4000-8000-000000000009',
    'a1000000-0000-4000-8000-000000000001',
    'BCH-HIST-01',
    'Nasi Ayam Goreng & Tumis Buncis',
    160,
    'MEDIUM',
    now() - interval '1 day 2 hours',
    'server_verified',
    'legacy-a1000000',
    array['kedelai'],
    null,
    'iGRjFI7PQq3avIilUcioWpoACekDqM9dou7SMoeZ2NkZ7lrGHW5oB+ki3GPBtKvJQiaoccgoZMHgSg+bcLXWCg==',
    now() - interval '1 day 2 hours'
  ),
  (
    'c2000000-0000-4000-8000-000000000012',
    'a2000000-0000-4000-8000-000000000002',
    'BCH-HIST-02',
    'Nasi Semur Daging & Tumis Wortel',
    140,
    'HIGH',
    now() - interval '2 days',
    'server_verified',
    'legacy-a2000000',
    array['kedelai'],
    null,
    '16USVWgRZcp0WOABpEKHX1/cxBavbEtYU7GP7TbRTary02E1tXEGoQn/0mzPU8BXM364mLh2QEwoaKZ+F7I+Cg==',
    now() - interval '2 days'
  );

-- 9. Historical Upstream Ingredient Logs
insert into public.ingredient_logs (
  id, sppg_id, batch_id, ingredient_name, supplier_name, supplier_batch_no, expiry_date, notes, created_by, created_at
)
values
  (
    '51000000-0000-4000-8000-000000000001',
    'a1000000-0000-4000-8000-000000000001',
    'c1000000-0000-4000-8000-000000000009',
    'Daging Ayam Segar',
    'UD Berkah Unggas Banyumas',
    'LOT-AYM-HIST01',
    (current_date + 1),
    'Diterima suhu dingin 4 C, kondisi segar',
    '10000000-0000-4000-8000-000000000001',
    now() - interval '1 day 3 hours'
  ),
  (
    '51000000-0000-4000-8000-000000000002',
    'a2000000-0000-4000-8000-000000000002',
    'c2000000-0000-4000-8000-000000000012',
    'Daging Sapi Has Dalam',
    'RPH Sokaraja Sejahtera',
    'LOT-SAP-HIST02',
    (current_date + 2),
    'Sertifikat NKV & halal terverifikasi',
    '10000000-0000-4000-8000-000000000002',
    now() - interval '2 days 1 hour'
  );

-- 10. Historical Transit Handovers (multi-school drop example on SPPG A)
insert into public.transit_handovers (
  id, batch_id, sppg_id, school_id, courier_user_id, courier_name,
  loaded_at, departed_at, arrived_at, handed_over_at, status, created_at
)
values
  (
    '61000000-0000-4000-8000-000000000001',
    'c1000000-0000-4000-8000-000000000009',
    'a1000000-0000-4000-8000-000000000001',
    'b1000000-0000-4000-8000-000000000001',
    '40000000-0000-4000-8000-000000000001',
    'Bapak Dedi (Kurir SPPG Purwokerto Utara)',
    now() - interval '1 day 1 hour 45 minutes',
    now() - interval '1 day 1 hour 45 minutes',
    now() - interval '1 day 1 hour 25 minutes',
    now() - interval '1 day 1 hour 25 minutes',
    'arrived',
    now() - interval '1 day 1 hour 45 minutes'
  ),
  (
    '61000000-0000-4000-8000-000000000002',
    'c1000000-0000-4000-8000-000000000009',
    'a1000000-0000-4000-8000-000000000001',
    'b1000000-0000-4000-8000-000000000002',
    '40000000-0000-4000-8000-000000000001',
    'Bapak Dedi (Kurir SPPG Purwokerto Utara)',
    now() - interval '1 day 1 hour 45 minutes',
    now() - interval '1 day 1 hour 45 minutes',
    now() - interval '1 day 1 hour 10 minutes',
    now() - interval '1 day 1 hour 10 minutes',
    'arrived',
    now() - interval '1 day 1 hour 45 minutes'
  );

-- 11. Historical School Inspections & Bank Sampel 48h
insert into public.school_inspections (
  id, batch_id, school_id, scanned_at, elapsed_minutes, bmkg_temp_c, bmkg_source,
  actual_temp_celsius, temp_source,
  danger_status, gps_within_radius, sample_photo_url, tflite_label, tflite_confidence,
  gemini_summary_json, manual_smell_ok, manual_visual_ok, manual_pack_ok, final_decision, created_at
)
values
  (
    'd1000000-0000-4000-8000-000000000004',
    'c1000000-0000-4000-8000-000000000009',
    'b1000000-0000-4000-8000-000000000001',
    now() - interval '1 day 1 hour 20 minutes',
    40,
    30.2,
    'live',
    30.5,
    'manual_thermometer',
    'GREEN',
    true,
    null,
    'fresh_likely',
    0.942,
    '{"summary":"Kondisi makanan segar dan kemasan utuh."}'::jsonb,
    true, true, true, 'APPROVED',
    now() - interval '1 day 1 hour 20 minutes'
  ),
  (
    'd1000000-0000-4000-8000-000000000007',
    'c2000000-0000-4000-8000-000000000012',
    'b2000000-0000-4000-8000-000000000003',
    now() - interval '1 day 23 hours',
    45,
    30.8,
    'live',
    null,
    'bmkg_estimate',
    'GREEN',
    true,
    null,
    'fresh_likely',
    0.930,
    '{"summary":"Semur daging dan tumis wortel layak konsumsi."}'::jsonb,
    true, true, true, 'APPROVED',
    now() - interval '1 day 23 hours'
  );

insert into public.sample_vaults (id, inspection_id, school_id, label_code, stored_at, expires_at, status)
values
  (
    'f1000000-0000-4000-8000-000000000002',
    'd1000000-0000-4000-8000-000000000004',
    'b1000000-0000-4000-8000-000000000001',
    'SMP-HIST-01',
    now() - interval '1 day 1 hour 18 minutes',
    now() + interval '22 hours 42 minutes',
    'active'
  );

-- 12. Historical Plate-Waste & Tray Return Logistics
insert into public.plate_waste_logs (id, batch_id, school_id, sppg_id, carb_waste_pct, protein_waste_pct, veg_waste_pct, photo_urls, ai_assisted, created_at)
values
  ('e1000000-0000-4000-8000-000000000002', 'c1000000-0000-4000-8000-000000000009', 'b1000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 15, 5, 25, '[]'::jsonb, true, now() - interval '1 day'),
  ('e2000000-0000-4000-8000-000000000008', 'c2000000-0000-4000-8000-000000000012', 'b2000000-0000-4000-8000-000000000003', 'a2000000-0000-4000-8000-000000000002', 20, 10, 35, '[]'::jsonb, true, now() - interval '1 day 20 hours');

insert into public.tray_return_logs (
  id, batch_id, sppg_id, school_id, trays_sent, trays_returned,
  return_status, sanitization_status, sanitization_checklist, returned_at, sanitized_at, sanitized_by, notes, created_at
)
values
  (
    '81000000-0000-4000-8000-000000000001',
    'c1000000-0000-4000-8000-000000000009',
    'a1000000-0000-4000-8000-000000000001',
    'b1000000-0000-4000-8000-000000000001',
    80,
    80,
    'sanitized',
    'sanitized_verified',
    '{"food_grade_soap_wash":true,"hot_running_rinse":true,"covered_drying":true}'::jsonb,
    now() - interval '23 hours',
    now() - interval '22 hours',
    '10000000-0000-4000-8000-000000000001',
    'Seluruh 80 ompreng kembali lengkap dan disanitasi.',
    now() - interval '23 hours'
  );

-- 13. Historical Clarified Alert (2 days ago, so B01 has history without triggering today's O01 modal)
insert into public.cluster_alerts (
  id, sppg_id, batch_id, reporter_school_id, stage, symptom_count, notes,
  broadcast_enabled, sample_label_code, pdf_dispatched,
  resolution_status, resolution_note, resolved_by, resolved_at, created_at
)
values
  (
    'a9000000-0000-4000-8000-000000000001',
    'a2000000-0000-4000-8000-000000000002',
    'c2000000-0000-4000-8000-000000000012',
    'b2000000-0000-4000-8000-000000000003',
    'pre_consumption',
    0,
    'Satu wadah ditemukan tutupnya kurang rapat saat pembongkaran.',
    true,
    null,
    true,
    'clarified_safe',
    'Hanya 1 wadah luar penyok saat transit; batch utama dinyatakan aman oleh SPPG & PIC sekolah.',
    '10000000-0000-4000-8000-000000000002',
    now() - interval '1 day 22 hours',
    now() - interval '1 day 23 hours'
  );

insert into public.alert_acknowledgements (id, alert_id, school_id, acknowledged_at)
values
  ('a9100000-0000-4000-8000-000000000001', 'a9000000-0000-4000-8000-000000000001', 'b2000000-0000-4000-8000-000000000003', now() - interval '1 day 22 hours 50 minutes');

insert into public.alert_resolution_audit_logs (
  id, alert_id, sppg_id, actor_user_id, actor_role, previous_status, new_status, resolution_note, created_at
)
values
  (
    'a9200000-0000-4000-8000-000000000001',
    'a9000000-0000-4000-8000-000000000001',
    'a2000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000002',
    'kitchen_admin',
    'active',
    'clarified_safe',
    'Hanya 1 wadah luar penyok saat transit; batch utama dinyatakan aman oleh SPPG & PIC sekolah.',
    now() - interval '1 day 22 hours'
  );

commit;
