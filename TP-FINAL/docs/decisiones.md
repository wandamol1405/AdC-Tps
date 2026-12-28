# Decisiones del TP Final

Registro de las decisiones de diseño y de trabajo acordadas entre las dos.
Cada decisión dice **qué** se decidió y **por qué**; si después se cambia, se
edita acá en el mismo PR que hace el cambio.

---

## 1. Convenciones de código y flujo de trabajo

Basadas en lo que ya usamos en TP1 y TP2, para que los módulos que escribimos
en paralelo se conecten sin sorpresas. Los ejemplos de referencia son
`TP2/rtl/result_sender.v` (FSM y cabecera) y `TP2/rtl/top.v` (instancias).

### 1.1 Nombres

| Qué                         | Convención                                            | Ejemplo (TP1/TP2)                                |
| --------------------------- | ----------------------------------------------------- | ------------------------------------------------ |
| Clock y reset               | `clk`, `reset`, **sin prefijo**                       | todos los módulos                                |
| Entradas                    | `i_` + snake_case                                     | `i_result`, `i_tx_full`                          |
| Salidas                     | `o_` + snake_case                                     | `o_w_data`, `o_wr`                               |
| Pulsos de 1 ciclo           | sufijo `_tick`                                        | `o_done_tick`, `s_tick`                          |
| Registros de FSM / datapath | `nombre_reg` (actual) y `nombre_next` (próximo)       | `state_reg`/`state_next`, `data_reg`/`data_next` |
| Cables internos             | snake_case, sin prefijo                               | `rx_data`, `enb_reg_A`                           |
| Parámetros                  | MAYÚSCULAS; anchos con `NB_`                          | `NB_DATA`, `NB_OP`, `CLK_FREQ`                   |
| Estados y constantes        | `localparam` en MAYÚSCULAS                            | `IDLE`, `SEND_RESULT`, `ADD`                     |
| Instancias                  | `u_` + nombre del módulo                              | `u_uart_rx`, `u_result_sender`                   |
| Archivos                    | un módulo por archivo, mismo nombre                   | `uart_rx.v` → `module uart_rx`                   |
| Testbenches                 | `tb_<modulo>.v`, el módulo bajo prueba se llama `dut` | `tb_uart_rx.v`                                   |

Excepciones y aclaraciones:

- **Puertos del `top`**: usan los nombres de la Basys 3 tal como en el `.xdc`
  (`sw`, `led`, `btnL`, `rx`, `tx`), sin `i_`/`o_`, para que coincidan con
  `constraints/`.
- En TP2 hay casos que no siguen la tabla (`in_rx` en `uart_rx`, `snap_result`
  sin `_reg`, `D_BIT` en vez de `NB_`). **El código nuevo sigue la tabla.** Si
  se reutiliza un módulo viejo, se renombra al adaptarlo; si se usa tal cual,
  se deja como está.
- Las instancias se conectan **siempre por nombre** (`.i_data(rx_data)`),
  nunca por posición.
- En los cables internos del `top`, el comentario dice quién la genera y quién
  la usa (`// uart_rx -> interface_rx`), como en `TP2/rtl/top.v`.

### 1.2 Reset

- **Sincrónico y activo alto**: `always @(posedge clk) if (reset) ...`.
  Nunca `posedge reset` en la lista de sensibilidad.
- Todo registro tiene valor de reset explícito, con el ancho correcto
  (`{NB_DATA{1'b0}}`, no `0` suelto, en los buses parametrizados).
- Un solo `reset` global que viene del botón (como `btnD` en TP2). Si hace
  falta otro, por ejemplo el reset del pipeline que dispara la Debug Unit, se
  le da un nombre propio (`i_pipe_reset`) y se anota en este archivo.

### 1.3 FSM en 3 bloques

Igual que `result_sender.v` y `uart_rx.v`:

1. **Registro de estado** (`always @(posedge clk)`, `<=`): reset o
   `x_reg <= x_next`. No lleva lógica adentro.
2. **Próximo estado** (`always @(*)`, `=`): arranca con
   `x_next = x_reg;` para todos los registros (evita latches) y después un
   `case (state_reg)`.
3. **Salidas** (`always @(*)`, `=`): arranca con valores por defecto y después
   un `case (state_reg)`.

Reglas comunes:

- Los estados son `localparam` con ancho explícito (`localparam [1:0] IDLE = 2'b00, ...`).
- Todo `case` tiene `default`. En el bloque 2 vuelve a `IDLE` (recuperación
  ante estados inválidos).
- `<=` solo en bloques con clock; `=` solo en `always @(*)`. Nunca mezclados.

### 1.4 Comentarios

Cada módulo arranca con una cabecera como la de TP2:

```verilog
// =============================================================================
// MODULO: <Nombre legible> (<archivo>.v)
//
// ¿QUE HACE ESTE MODULO?
// <Qué hace, en 2-5 líneas: qué entra, qué sale, cuándo actúa.>
//
// <Secciones opcionales en MAYÚSCULAS si hacen falta: TIMING, HANDSHAKE,
//  PROTOCOLO, DIAGRAMA ASCII de conexiones, etc.>
// =============================================================================
```

Además:

- Cada puerto y cada parámetro lleva un comentario corto al costado.
- Los bloques se separan con banners (`// ---- ESTADOS ----`,
  `// ==== BLOQUE 1: REGISTRO DE ESTADO ====`).
- Los comentarios se escriben en español y explican **por qué**, no repiten el
  código.

### 1.5 Testbenches

- `` `timescale 1ns / 1ps `` en la primera línea y clock de 100 MHz (`always #5 clk = ~clk;`).
- Son autoverificables: un contador `errors` y mensajes `[OK]` / `[ERROR]`
  por caso. Al final se imprime `RESULTADO: TODOS LOS CASOS PASARON` o la
  cantidad de errores, y después `$finish`.
- Cada módulo nuevo entra al repo con su testbench, salvo los que sean puro
  cableado.

### 1.6 Ramas

Mismo esquema que en TP2 (`main` ← `dev-tp2` ← `dev-tp2X-...`):

```
main                       solo entregas / hitos, siempre funcional
 └── dev-tpf               integración del TP final: siempre sintetiza y pasan los tb
      ├── dev-tpf-27-definir-convenciones-de-código-y-flujo-de-ramas
      ├── dev-tpf-<N>-etapa-if
      └── dev-tpf-<N>-fix-alu-sll
```

- **Una rama por issue**, creada desde `dev-tpf` con el botón "Create a
  branch" de la issue en GitHub o a mano con el nombre `dev-tpf-<N>-<descripcion>`.
  Así el número de issue queda en el nombre de la rama.
- Antes de abrir el PR se actualiza la rama con `dev-tpf` (`git merge dev-tpf`)
  y se verifica que compile y que pasen los testbenches que toca.
- Nunca se hace commit directo en `main` ni en `dev-tpf`.
- `dev-tpf` → `main` se mergea en hitos acordados (pipeline integrado, Debug
  Unit andando, entrega final) con un PR propio, como el #24 de TP2.

### 1.7 Pull requests

- PR de `dev-tpf-<N>-...` hacia `dev-tpf`, **revisado y aprobado por la otra**
  antes del merge. Quien abre el PR no lo aprueba.
- Descripción con el formato que ya usamos en TP2:
  - `## Resumen`: qué se agrega o cambia y por qué.
  - `## Cómo se probó`: testbench, captura de la forma de onda o prueba en placa.
  - `Closes #N` al final.
- **Ojo con `Closes #N`**: GitHub solo cierra la issue sola cuando el PR entra a
  la rama por defecto (`main`). En los PRs hacia `dev-tpf` el `Closes #N` queda
  como referencia, pero **la issue se cierra a mano al mergear**. En el PR
  `dev-tpf` → `main` se listan los `Closes #N` pendientes.
- Commits: título corto en imperativo que diga qué cambia (`Add uart_rx FSM`,
  `Agrega generador de inmediatos`). Un commit por cambio lógico.

---

## 2. UART: Velocidad de comunicación (Baud Rate) y reloj

### 2.1 Elección de 115200 baud

- **Qué se decidió:** Usar un baud rate de **115200 baud** (8N1, sobremuestreo 16x) para la UART con el clock de 100 MHz de la Basys 3 (`CLK_FREQ = 100000000`, `BAUD_RATE = 115200`, `OVERSAMPLE = 16`).
- **Por qué:** En TP2 se usó 19200 baud porque la transferencia era de 2 bytes esporádicos. En el TP Final la Debug Unit transmite volcados completos (32 registros de 32 bits, latches de las etapas del pipeline y memoria) tanto en ejecución paso a paso como al finalizar. A 19200 baud cada volcado introduciría una latencia perceptible; 115200 baud multiplica la velocidad por 6 y es soportado nativamente por el puente USB-serie de la Basys 3 y la PC.

### 2.2 Cálculo del divisor y error por truncado

En [`baud_rate_generator.v`](../rtl/baud_rate_generator.v), el divisor entero se calcula como:

$$\text{BAUD\_DIV} = \frac{f_{\text{clk}}}{\text{BAUD\_RATE} \times \text{OVERSAMPLE}}$$

1. **Divisor ideal:**
   $$N_{\text{ideal}} = \frac{100.000.000}{115.200 \times 16} = \frac{100.000.000}{1.843.200} \approx 54,25347$$

2. **Divisor entero en hardware:**
   Al ser división entera en Verilog (`localparam integer BAUD_DIV = ...`), el valor se trunca a:
   $$N = 54$$
   (Genera un contador de `BAUD_DIV_WIDTH = $clog2(54) = 6` bits, contando de 0 a 53).

3. **Baud rate real resultante:**
   $$\text{Baud}_{\text{real}} = \frac{100.000.000}{54 \times 16} = \frac{100.000.000}{864} \approx 115.740,74\text{ baud}$$

4. **Error porcentual relativo:**
   $$\text{Error} = \frac{115.740,74 - 115.200}{115.200} \times 100\% \approx +0,47\%$$

### 2.3 Justificación de tolerancia

- La tolerancia estándar admisible para comunicaciones UART asincrónicas (8N1: 1 bit start, 8 datos, 1 stop) es de aproximadamente **$\pm 2\%$ a $\pm 3\%$**.
- Como el receptor se resincroniza en el flanco de bajada del bit de *Start*, el peor caso de desvío temporal acumulado ocurre en el muestreo del bit de *Stop* ($9,5$ periodos de bit):
  $$\text{Deriva acumulada} = 9,5 \times 0,47\% \approx 4,46\% \text{ de un bit}$$
  Dado que el muestreo de cada bit se realiza en su punto medio (con un margen de tolerancia de $\pm 50\%$), una deriva del $4,5\%$ garantiza un enlace completamente robusto y sin errores de recepción.

> [!NOTE]
> Si en la Fase 7 se incorpora un *Clock Wizard* que modifique la frecuencia de reloj del sistema (ej. para relajar timing del pipeline), se deberá recalcular este divisor y verificar que el error se mantenga dentro del margen admisible.


### 2.4 Sincronizador de `rx` en un módulo propio

- **Qué se decidió:** El par de flip-flops con `ASYNC_REG` que en TP2 estaba
  escrito dentro de `top.v` pasa a [`sync_2ff.v`](../rtl/sync_2ff.v) (con su
  testbench `sim/tb_sync_2ff.v`). El top del TP final lo instancia entre el pin
  `rx` y `uart_rx`.
- **Por qué:** Copiando solo `uart_rx.v` el sincronizador se perdía sin que
  nada fallara en simulación (en simulación no hay metaestabilidad). Como
  módulo propio no se puede olvidar y se puede reutilizar para cualquier otra
  entrada asincrónica (botones). Arranca en 1 en reset para no simular un
  *start bit*.

### 2.5 Sin FIFO en la salida: la Debug Unit espera la bandera

- **Qué se decidió:** `interface_tx` queda como está (buffer de un solo byte).
  La Debug Unit manda un byte con `o_wr` solo cuando `i_tx_full = 0` y espera
  a que se libere para mandar el siguiente.
- **Por qué:**
  - Un FIFO **no hace más rápido el volcado**: el cuello de botella es la línea
    serie (10 bits × 8,64 µs ≈ 86,4 µs por byte a 115200, unos 11,5 KB/s). Con
    un buffer de un byte, entre el `tx_done` de un byte y el *start bit* del
    siguiente pasan unos pocos ciclos de clock, contra 8640 ciclos que dura el
    byte: la línea queda ocupada prácticamente todo el tiempo.
  - Lo único que daría un FIFO es liberar a la Debug Unit mientras se
    transmite, y no tiene nada más que hacer: durante el volcado el pipeline
    está congelado (regla 3 del modelo comando → respuesta en `PLAN.md`).
  - Menos hardware y menos casos para verificar (FIFO lleno/vacío, BRAM o
    registros).
- **Cuándo revisarlo:** si más adelante la Debug Unit necesitara responder un
  comando mientras transmite, o si el volcado se armara en ráfagas desde una
  memoria con latencia.

### 2.6 Qué se reutiliza del TP2 y qué se toma como base

| Módulo (TP2)          | Decisión                    | Motivo                                                                 |
| --------------------- | --------------------------- | ---------------------------------------------------------------------- |
| `uart_rx`, `uart_tx`  | Reutilizar tal cual         | Probados; los testbenches pasan en `TP-FINAL/sim/`                     |
| `interface_rx`/`_tx`  | Reutilizar tal cual         | Idem; sin FIFO (§2.5)                                                  |
| `baud_rate_generator` | Reutilizar, 115200 por defecto | §2.1–2.3                                                            |
| sincronizador en `top`| Extraer a `sync_2ff`        | §2.4                                                                   |
| `loader_uart`         | Base para la Debug Unit     | Ver abajo; no se copia a `TP-FINAL/rtl/`                               |
| `result_sender`       | Base para la Debug Unit     | Ver abajo; no se copia a `TP-FINAL/rtl/`                               |
| `top`, `ALU`, `reg_bank`, `load_ctrl`, `debounce` | No se copian | Son del TP2 (switches, ALU de MIPS); la ALU de RISC-V se adapta en su propia issue desde `TP2/rtl/ALU.v` |

Los módulos reutilizados **mantienen sus nombres de TP2** (`D_BIT`, `in_rx`,
`tx_start`, etc.) porque se usan sin cambios (§1.1).

**Qué se toma de `loader_uart` (lado recepción):**

- El handshake con `interface_rx`: esperar `i_rx_empty = 0`, usar `i_r_data`
  y pulsar `o_rd` en ese mismo ciclo para liberar el buffer.
- El esquema "primer byte = comando, siguientes = datos" (`WAIT_CMD` →
  `WAIT_VALUE`), que se generaliza a comandos con una cantidad de bytes de
  argumento que depende del comando (ej. carga de programa).

**Qué se toma de `result_sender` (lado transmisión):**

- El handshake con `interface_tx`: `o_wr = !i_tx_full` en la lógica de salida
  y avance de estado en el mismo ciclo en que se escribe, así cada byte se
  envía exactamente una vez.
- La idea de la "foto": los datos a enviar quedan fijos mientras dura el
  envío. En el TP final esto lo garantiza el pipeline congelado.
- La secuencia fija `SEND_RESULT` → `SEND_STATUS` se reemplaza por **un único
  estado de envío con contadores** (byte dentro de la palabra e índice de
  registro / latch / dirección de memoria) para recorrer el volcado en el
  orden fijo de `docs/protocolo.md`.

**Qué no se toma:** el disparo "cuando cambia el resultado" de
`result_sender` (modelo a demanda) y las salidas atadas a la ALU de
`loader_uart` (`o_enb_reg_A`/`_B`/`_OP`).

De ambos se mantiene la FSM en 3 bloques de §1.3.

---

## 3. Pipeline

### 3.1 Condición de salto: comparador dedicado, sin Zero en la ALU

- **Qué se decidió:** `beq` y `bne` se resuelven con un comparador de igualdad
  propio (`eq = (rs1 == rs2)`), separado de la ALU. La ALU **no** tiene salida
  `o_zero`. El comparador toma los operandos **después** de los muxes de
  forwarding, como en el diagrama de `PLAN.md`.

  ```verilog
  assign eq          = (rs1_fwd == rs2_fwd);
  assign take_branch = (is_beq & eq) | (is_bne & ~eq);
  assign pc_src      = take_branch | is_jal | is_jalr;
  ```

- **Alternativa descartada:** el datapath de Patterson & Hennessy resta los
  operandos en la ALU y usa `Zero = (resultado == 0)`. Es correcto y ahorra el
  comparador, porque en un `beq` la ALU está libre. Tampoco es un requisito
  de RISC-V, que no define registro de flags: solo pide saltar según
  `rs1 == rs2`.
- **Por qué:**
  - **Camino más corto.** Con Zero, la condición recorre en serie forwarding →
    resta (cadena de carry de 32 bits) → mux de la ALU → detección de cero →
    mux del PC. Con el comparador se evitan la resta y el mux de la ALU. Es una
    expectativa de diseño: se verifica con el reporte de timing de Vivado al
    analizar el camino crítico (consigna, §8).
  - **No ata los saltos a EX.** Si se adelantan a ID para bajar la penalidad de
    2 ciclos a 1, el comparador se puede mover; el Zero no, porque la ALU está
    en EX. Dónde se resuelven los saltos sigue abierto.
  - **Separa responsabilidades.** La ALU control no necesita un caso para los
    branches, y el comparador se prueba solo.
- **Costo:** un comparador de igualdad de 32 bits, chico frente al resto del
  datapath.
- **Consecuencias:**
  - En `beq`/`bne` el resultado de la ALU no se usa: la unidad de control tiene
    que dejar en 0 la escritura de registros y de memoria.
  - El destino del salto se calcula aparte de la condición: `PC + imm` para
    `beq`, `bne` y `jal`, y `(rs1 + imm)` con el bit 0 en 0 para `jalr`.
- **Cuándo revisarlo:** si se agregan `blt`, `bge`, `bltu` o `bgeu` (fuera de la
  consigna), que necesitan comparar por menor además de por igualdad.
