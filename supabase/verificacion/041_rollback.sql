-- Reversa de 041_membresias_rol_solo_lectura.sql.
-- OJO: quita el acceso a todos los usuarios 'solo_lectura' (borra sus
-- filas de membresias). Va primero a propósito: si se sacaran antes las
-- políticas, esos usuarios quedarían pudiendo editar reservas.
begin;

delete from membresias where rol = 'solo_lectura';

drop policy if exists "solo_lectura_no_ins" on reservas;
drop policy if exists "solo_lectura_no_upd" on reservas;
drop policy if exists "solo_lectura_no_del" on reservas;
drop policy if exists "solo_lectura_no_sel" on email_logs;
drop policy if exists "comprobantes_solo_lectura_no_ins" on storage.objects;
drop policy if exists "comprobantes_solo_lectura_no_upd" on storage.objects;
drop policy if exists "comprobantes_solo_lectura_no_del" on storage.objects;

alter table membresias drop constraint if exists membresias_rol_check;
alter table membresias add constraint membresias_rol_check
  check (rol in ('completo', 'limitado_caja_silvia', 'limitado_reservas'));

commit;
