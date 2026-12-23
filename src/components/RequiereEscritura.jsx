import { Navigate, useParams } from 'react-router-dom'
import { useComplejo } from '../context/ComplejoContext'

// Guard de las pantallas que sólo sirven para modificar datos (nueva
// reserva, editar, pago): con rol='solo_lectura' redirige a Reservas.
// Es sólo UX — el bloqueo real es RLS, ver
// 041_membresias_rol_solo_lectura.sql. Espera a que carguen las
// membresías para no mostrar el formulario un instante antes de saber
// el rol.
export default function RequiereEscritura({ children }) {
  const { complejoSlug } = useParams()
  const { soloLectura, cargando } = useComplejo()
  if (cargando) return null
  if (soloLectura) return <Navigate to={`/${complejoSlug}/reservas`} replace />
  return children
}
