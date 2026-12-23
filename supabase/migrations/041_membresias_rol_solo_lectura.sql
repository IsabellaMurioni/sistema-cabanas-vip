-- ============================================================
-- 041_membresias_rol_solo_lectura.sql
-- Nuevo rol 'solo_lectura': ve Reservas, Disponibilidad y "Complejos
-- del mar" en los complejos donde tenga membresía, y no puede crear,
-- editar ni borrar nada. Sin acceso a Caja, Ganancias ni Precios.
--
-- Las políticas nuevas son RESTRICTIVE: se suman (AND) a las que ya
-- existen en vez de reemplazarlas. Para cualquier usuario sin una
-- membresía 'solo_lectura' la condición siempre es verdadera, así que
-- nadie más cambia de comportamiento, y el bloqueo vale aunque el
-- entorno tenga alguna política permisiva que no esté en este repo.
--
-- Caja y Precios no se tocan: sus políticas (021/024/025) ya listan
-- los roles permitidos, y 'solo_lectura' no está en ninguna.
--
-- Orden: correr esto ANTES de publicar la app, y dar de alta usuarios
-- con este rol DESPUÉS de publicarla (la app vieja no conoce el rol y
-- mostraría todo el menú).
-- Reversa: supabase/verificacion/041_rollback.sql
-- ============================================================

begin;

alter table membresias drop constraint if exists membresias_rol_check;
alter table membresias add constraint membresias_rol_check
  check (rol in ('completo', 'limitado_caja_silvia', 'limitado_reservas', 'solo_lectura'));

-- ── reservas: lectura igual que siempre, escritura bloqueada ──
drop policy if exists "solo_lectura_no_ins" on reservas;
drop policy if exists "solo_lectura_no_upd" on reservas;
drop policy if exists "solo_lectura_no_del" on reservas;

create policy "solo_lectura_no_ins" on reservas as restrictive for insert to authenticated
  with check (complejo_id not in (select complejo_id from membresias where user_id = auth.uid() and rol = 'solo_lectura'));
create policy "solo_lectura_no_upd" on reservas as restrictive for update to authenticated
  using (complejo_id not in (select complejo_id from membresias where user_id = auth.uid() and rol = 'solo_lectura'));
create policy "solo_lectura_no_del" on reservas as restrictive for delete to authenticated
  using (complejo_id not in (select complejo_id from membresias where user_id = auth.uid() and rol = 'solo_lectura'));

-- ── email_logs: no es parte de las secciones habilitadas ──
drop policy if exists "solo_lectura_no_sel" on email_logs;
create policy "solo_lectura_no_sel" on email_logs as restrictive for select to authenticated
  using (not exists (select 1 from membresias where user_id = auth.uid() and rol = 'solo_lectura'));

-- ── Storage "comprobantes": los archivos no están asociados a un
--    complejo, así que alcanza con tener UNA membresía 'solo_lectura'
--    para no poder subir, pisar ni borrar comprobantes.
drop policy if exists "comprobantes_solo_lectura_no_ins" on storage.objects;
drop policy if exists "comprobantes_solo_lectura_no_upd" on storage.objects;
drop policy if exists "comprobantes_solo_lectura_no_del" on storage.objects;

create policy "comprobantes_solo_lectura_no_ins" on storage.objects as restrictive for insert to authenticated
  with check (bucket_id <> 'comprobantes' or not exists (select 1 from public.membresias where user_id = auth.uid() and rol = 'solo_lectura'));
create policy "comprobantes_solo_lectura_no_upd" on storage.objects as restrictive for update to authenticated
  using (bucket_id <> 'comprobantes' or not exists (select 1 from public.membresias where user_id = auth.uid() and rol = 'solo_lectura'));
create policy "comprobantes_solo_lectura_no_del" on storage.objects as restrictive for delete to authenticated
  using (bucket_id <> 'comprobantes' or not exists (select 1 from public.membresias where user_id = auth.uid() and rol = 'solo_lectura'));

commit;
