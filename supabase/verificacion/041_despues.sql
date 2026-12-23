-- Correr DESPUÉS de 041 y de dar de alta al menos un usuario con
-- rol='solo_lectura'. Se hace pasar por cada uno de esos usuarios y
-- comprueba qué puede leer y escribir de verdad.
--
-- No deja cambios: si todo está bien, ninguna escritura llega a pasar;
-- si alguna pasara, el bloque falla con "FALLA: ..." y se deshace entero.
do $$
declare
  u uuid;
  t text;
  n bigint;
  esperadas bigint;
  un_complejo uuid;
  una_cabana text;
  bloqueado boolean;
begin
  if not exists (select 1 from membresias where rol = 'solo_lectura') then
    raise exception 'FALLA: no hay ningún usuario con rol solo_lectura para probar';
  end if;

  for u in select distinct user_id from membresias where rol = 'solo_lectura' loop
    if exists (select 1 from membresias where user_id = u and rol <> 'solo_lectura') then
      raise exception 'FALLA: el usuario % tiene además otro rol en algún complejo', u;
    end if;

    select count(*) into esperadas from reservas
      where complejo_id in (select complejo_id from membresias where user_id = u);
    -- Una cabaña real: el trigger de 033 rechaza nombres inexistentes, y
    -- acá interesa que lo que frene el alta sea el permiso.
    select c.complejo_id, c.nombre into un_complejo, una_cabana
      from cabanas c join membresias m on m.complejo_id = c.complejo_id
      where m.user_id = u limit 1;

    perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
    perform set_config('request.jwt.claim.sub', u::text, true);
    perform set_config('role', 'authenticated', true);

    if auth.uid() is distinct from u then
      raise exception 'FALLA: no se pudo simular la sesión del usuario %', u;
    end if;

    -- Lo que SÍ tiene que ver
    select count(*) into n from reservas;
    if n <> esperadas then
      raise exception 'FALLA: ve % reservas y debería ver %', n, esperadas;
    end if;

    -- Lo que NO tiene que ver
    foreach t in array array['caja_silvia','caja_juli','caja_banco','caja_mercado_pago',
      'movimientos_caja','cierres_caja','cierre_reconciliacion','cierre_reparto_ganancia',
      'periodos_precios','precios_pax','email_logs'] loop
      execute format('select count(*) from %I', t) into n;
      if n > 0 then raise exception 'FALLA: puede leer % filas de %', n, t; end if;
    end loop;

    -- Lo que NO tiene que poder modificar
    update reservas set nombre_apellido = nombre_apellido;
    get diagnostics n = row_count;
    if n > 0 then raise exception 'FALLA: puede editar % reservas', n; end if;

    delete from reservas;
    get diagnostics n = row_count;
    if n > 0 then raise exception 'FALLA: puede borrar % reservas', n; end if;

    bloqueado := false;
    begin
      insert into reservas (complejo_id, codigo, nombre_apellido, cabana, pax, fecha_entrada, fecha_salida)
      values (un_complejo, 'ZSOLOLECTURA', 'AUTOTEST_solo_lectura', una_cabana, 1, '2099-01-01', '2099-01-02');
    exception when insufficient_privilege then bloqueado := true;
    end;
    if not bloqueado then raise exception 'FALLA: puede crear reservas'; end if;

    bloqueado := false;
    begin
      insert into membresias (user_id, complejo_id, rol) values (u, gen_random_uuid(), 'completo');
    exception when insufficient_privilege then bloqueado := true;
    end;
    if not bloqueado then raise exception 'FALLA: puede darse permisos a sí mismo'; end if;

    update membresias set rol = 'completo';
    get diagnostics n = row_count;
    if n > 0 then raise exception 'FALLA: puede cambiar su propio rol'; end if;

    bloqueado := false;
    begin
      insert into storage.objects (bucket_id, name) values ('comprobantes', 'AUTOTEST_solo_lectura');
    exception when insufficient_privilege then bloqueado := true;
    end;
    if not bloqueado then raise exception 'FALLA: puede subir comprobantes'; end if;

    perform set_config('role', 'none', true);
  end loop;
end $$;

select 'OK: solo_lectura lee reservas y no puede ver ni modificar nada más' as resultado,
       count(distinct user_id) as usuarios_probados
from membresias where rol = 'solo_lectura';
