// rol='solo_lectura' (041_membresias_rol_solo_lectura.sql): ve Reservas,
// Disponibilidad y Complejos del mar, sin ninguna acción que modifique
// datos. El bloqueo real es RLS (ver supabase/verificacion/) — esto
// cubre que la UI no ofrezca lo que la base va a rechazar.
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { render, screen } from '@testing-library/react'
import { MemoryRouter, Routes, Route } from 'react-router-dom'

vi.mock('../../src/lib/supabase', () => ({ supabase: { from: vi.fn() } }))
vi.mock('../../src/context/ComplejoContext', async (importOriginal) => {
  const actual = await importOriginal()
  return { ...actual, useComplejo: vi.fn() }
})

import { supabase } from '../../src/lib/supabase'
import { useComplejo, navItemsVisibles, esSoloLectura } from '../../src/context/ComplejoContext'
import { tabsCajaVipVisibles } from '../../src/pages/Caja'
import Reservas from '../../src/pages/Reservas'
import ReservaDetalle from '../../src/pages/ReservaDetalle'
import RequiereEscritura from '../../src/components/RequiereEscritura'

const RESERVA = {
  id: 'r1', codigo: 'A2500', nombre_apellido: 'Huésped', cabana: 'Cabaña 1',
  fecha_entrada: '2026-01-01', fecha_salida: '2026-01-03', noches: 2,
  monto_total: 1000, estado: 'Confirmada', mes: 'Enero',
}

function mockContexto(extra) {
  useComplejo.mockReturnValue({
    complejoActivo: { id: 'c1', slug: 'mimmo', nombre: 'Mimmo' },
    getCabanaColor: () => '#123456', cabanasPorGrupo: [], cargando: false,
    soloLectura: false, ...extra,
  })
}

beforeEach(() => {
  supabase.from.mockReturnValue({
    select: () => ({
      eq: () => ({
        order: () => Promise.resolve({ data: [RESERVA], error: null }),
        single: () => Promise.resolve({ data: RESERVA, error: null }),
      }),
    }),
  })
})

const boton = (name) => screen.queryByRole('button', { name })

describe('menú y rol', () => {
  it('ve sólo Reservas, Disponibilidad y Complejos del mar', () => {
    const nav = ['Reservas', 'Disponibilidad', 'Caja', 'Ganancias', 'Precios', 'Complejos del mar'].map((label) => ({ label }))
    expect(navItemsVisibles(nav, 'solo_lectura').map((i) => i.label))
      .toEqual(['Reservas', 'Disponibilidad', 'Complejos del mar'])
    expect(tabsCajaVipVisibles('solo_lectura')).toEqual([])
  })

  it('ningún otro rol es de sólo lectura', () => {
    expect(esSoloLectura('solo_lectura')).toBe(true)
    for (const rol of ['completo', 'limitado_caja_silvia', 'limitado_reservas', undefined]) {
      expect(esSoloLectura(rol)).toBe(false)
    }
  })
})

describe.each([[true], [false]])('acciones con soloLectura=%s', (soloLectura) => {
  it('lista de reservas', async () => {
    mockContexto({ soloLectura })
    render(<MemoryRouter><Reservas /></MemoryRouter>)
    await screen.findByText('A2500')
    expect(boton('Ver')).toBeInTheDocument()
    for (const accion of ['+ Nueva reserva', 'Editar', 'Pago', 'Finalizar', 'Eliminar']) {
      expect(boton(accion) === null).toBe(soloLectura)
    }
  })

  it('detalle de reserva', async () => {
    mockContexto({ soloLectura })
    render(<MemoryRouter><ReservaDetalle /></MemoryRouter>)
    await screen.findByText('A2500')
    for (const accion of ['Editar', 'Finalizar']) {
      expect(boton(accion) === null).toBe(soloLectura)
    }
  })
})

describe('RequiereEscritura — URL escrita a mano', () => {
  const abrir = () => render(
    <MemoryRouter initialEntries={['/mimmo/reservas/nueva']}>
      <Routes>
        <Route path="/:complejoSlug/reservas" element={<p>lista</p>} />
        <Route path="/:complejoSlug/reservas/nueva" element={<RequiereEscritura><p>formulario</p></RequiereEscritura>} />
      </Routes>
    </MemoryRouter>
  )

  it('sólo lectura vuelve a Reservas', () => {
    mockContexto({ soloLectura: true })
    abrir()
    expect(screen.getByText('lista')).toBeInTheDocument()
  })

  it('el resto entra al formulario', () => {
    mockContexto({ soloLectura: false })
    abrir()
    expect(screen.getByText('formulario')).toBeInTheDocument()
  })

  it('mientras carga no muestra el formulario', () => {
    mockContexto({ cargando: true })
    abrir()
    expect(screen.queryByText('formulario')).not.toBeInTheDocument()
  })
})
