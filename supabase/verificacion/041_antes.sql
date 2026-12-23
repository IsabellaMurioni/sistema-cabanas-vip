-- Correr ANTES de 041, en cada entorno. Sólo lee.
-- Lista las políticas y el estado de RLS de todas las tablas de la app,
-- para detectar diferencias entre staging y producción.
select t.schemaname as esquema, t.tablename as tabla, t.rowsecurity as rls_activo,
       p.policyname as politica, p.permissive as tipo, p.cmd as operacion,
       p.roles::text as roles, p.qual as condicion, p.with_check as condicion_escritura
from pg_tables t
left join pg_policies p on p.schemaname = t.schemaname and p.tablename = t.tablename
where t.schemaname = 'public' or (t.schemaname = 'storage' and t.tablename = 'objects')
order by 1, 2, 6, 4;
