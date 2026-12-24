# Guía de instrucciones RISC-V: pasos y componentes del datapath

Autoras: Molina, Maria Wanda · Verdú, Melisa Noel — diciembre 2026

Toda instrucción del TP se arma con los mismos componentes de la sección 4.3 del libro: cambia cuáles usa y qué selecciona cada mux. Esta guía recorre, instrucción por instrucción, qué pasos hace y qué componentes atraviesa, para que al diseñar la unidad de control y el pipeline no quede ningún camino de datos sin cubrir.

## Cómo usar esta guía

La sección 4.3 de Patterson & Hennessy (*Computer Organization and Design — RISC-V Edition*) arma el datapath de a partes: primero la búsqueda de instrucción, después las instrucciones R, las de memoria y los saltos, y al final las combina con multiplexores. El libro solo cubre `add`, `sub`, `and`, `or`, `ld`, `sd` y `beq`; esta guía extiende el mismo razonamiento a todas las instrucciones que pide la consigna.

Tres diferencias con el libro para tener presentes:

- **El libro es RV64, el TP es RV32.** Donde el libro dice 64 bits, `ld` y `sd`, en el TP son 32 bits, `lw` y `sw`. El propio libro aclara que en la versión de 32 bits casi todos los caminos son de 32 bits.
- **El libro hace todo en un ciclo (monociclo).** Los pasos de esta guía son los mismos en el pipeline: cada paso cae en una etapa (IF, ID, EX, MEM, WB), y entre etapas los datos viajan por los latches.
- **El TP necesita instrucciones que el libro no muestra** (`jal`, `jalr`, `lui`, `bne`, loads y stores de byte y media palabra, shifts). Para ellas hay que agregar entradas a los muxes y señales de control; la última sección lo resume.

## Componentes del datapath

El libro distingue dos tipos de elementos: los **de estado** (guardan un valor y se escriben en el flanco de clock) y los **combinacionales** (la salida depende solo de las entradas). Los nombres de las señales son los del libro (figuras 4.5 a 4.11 y 4.16).

| Componente | Tipo | Entradas → salidas | Señal de control | Etapa del pipeline | Para qué sirve |
| --- | --- | --- | --- | --- | --- |
| PC | Estado | próximo PC → dirección de la instrucción actual | ninguna en el libro (en el TP: enable para stall y paso a paso) | IF | Guarda la dirección de la instrucción que se ejecuta |
| Memoria de instrucciones | Se trata como combinacional | dirección → instrucción de 32 bits | ninguna (solo se lee; en el TP la escribe la Debug Unit al cargar) | IF | Entrega la instrucción |
| Sumador PC + 4 | Combinacional | PC, 4 → PC + 4 | ninguna (siempre suma) | IF | Dirección de la instrucción siguiente |
| Banco de registros | Estado | rs1, rs2 (5 bits c/u) → dato 1, dato 2; rd + dato de escritura | RegWrite | Lee en ID, escribe en WB | 32 registros de 32 bits; x0 siempre vale 0 |
| Generador de inmediatos (ImmGen) | Combinacional | instrucción → inmediato extendido en signo a 32 bits | ninguna (decide el formato por el opcode) | ID | Arma el inmediato de cada formato (I, S, B, U, J) |
| ALU | Combinacional | operando A, operando B → resultado + Zero | operación de la ALU (4 bits, la genera ALU control) | EX | Aritmética, lógica, shifts, comparación y cálculo de direcciones |
| ALU control | Combinacional | ALUOp + funct3 + bit 30 (funct7) → operación de la ALU | ALUOp (de la unidad de control) | EX | Traduce la instrucción al código de operación de la ALU |
| Sumador de saltos | Combinacional | PC, inmediato × 2 → destino de salto | ninguna | EX (o ID si se adelanta) | Calcula PC + desplazamiento para `beq`, `bne`, `jal` |
| Memoria de datos | Estado | dirección, dato a escribir → dato leído | MemRead, MemWrite | MEM | Loads y stores |
| Mux ALUSrc | Combinacional | dato 2 \| inmediato → operando B | ALUSrc | EX | Registro o inmediato como segundo operando |
| Mux MemtoReg | Combinacional | resultado ALU \| dato leído → dato de escritura | MemtoReg | WB | Qué se escribe en rd |
| Mux PCSrc | Combinacional | PC + 4 \| destino de salto → próximo PC | PCSrc = Branch AND Zero | IF | Si el salto se toma o no |

Dos detalles del libro que impactan en el diseño:

- El “shift left 1” del sumador de saltos no es hardware: es concatenar un 0 a la derecha del inmediato, porque los desplazamientos de salto están en medias palabras.
- Memorias de instrucciones y de datos separadas: el libro lo justifica porque una memoria de un puerto no puede atender dos accesos en el mismo ciclo. En el pipeline además evita un riesgo estructural.

## Pasos comunes a todas las instrucciones

Los dos primeros pasos son iguales para cualquier instrucción; las diferencias empiezan en EX.

1. **Búsqueda (IF).** Componentes: PC, memoria de instrucciones, sumador PC + 4, mux PCSrc.
   - El PC direcciona la memoria de instrucciones y sale la instrucción de 32 bits.
   - En paralelo, el sumador calcula PC + 4.
   - Al final del ciclo el PC se actualiza con PC + 4 o con el destino de salto, según PCSrc.
2. **Decodificación y lectura de registros (ID).** Componentes: banco de registros, generador de inmediatos, unidad de control.
   - Los campos de la instrucción van directo a sus destinos: bits \[19:15\] = rs1, \[24:20\] = rs2, \[11:7\] = rd.
   - El banco de registros lee rs1 y rs2 siempre, aunque la instrucción no los use: leer de más no rompe nada.
   - El generador de inmediatos arma el inmediato según el formato.
   - La unidad de control mira el opcode (bits \[6:0\]) y genera todas las señales que se usan en las etapas siguientes.

### Dónde están los campos en cada formato

La ventaja de RISC-V es que rs1, rs2 y rd están siempre en las mismas posiciones, así que se pueden leer los registros antes de saber qué instrucción es. Lo que cambia entre formatos es dónde está el inmediato.

| Formato | Instrucciones del TP | rs1 | rs2 | rd | Inmediato |
| --- | --- | :-: | :-: | :-: | --- |
| R | `add` `sub` `sll` `srl` `sra` `and` `or` `xor` `slt` `sltu` | ✓ | ✓ | ✓ | — |
| I | `addi` `andi` `ori` `xori` `slti` `sltiu` `slli` `srli` `srai`, loads, `jalr` | ✓ | — | ✓ | imm\[11:0\] = inst\[31:20\] |
| S | `sb` `sh` `sw` | ✓ | ✓ | — | imm\[11:5\] = inst\[31:25\], imm\[4:0\] = inst\[11:7\] |
| B | `beq` `bne` | ✓ | ✓ | — | imm\[12\|10:5\] = inst\[31:25\], imm\[4:1\|11\] = inst\[11:7\], imm\[0\] = 0 |
| U | `lui` | — | — | ✓ | imm\[31:12\] = inst\[31:12\], imm\[11:0\] = 0 |
| J | `jal` | — | — | ✓ | imm\[20\|10:1\|11\|19:12\] = inst\[31:12\], imm\[0\] = 0 |

En todos los formatos el bit de signo del inmediato es `inst[31]`, lo que permite empezar la extensión de signo sin esperar a decodificar. Los shifts inmediatos (`slli`, `srli`, `srai`) son formato I pero solo usan `inst[24:20]` como monto; `inst[30]` distingue `srai` de `srli`.

## Recorrido por tipo de instrucción

Cada recorrido parte de los dos pasos comunes (IF e ID) y sigue desde EX. Las instrucciones `add`, `ld`/`sd` y `beq` siguen los pasos que describe el libro en las figuras 4.19 a 4.21; el resto aplica el mismo razonamiento.

### Tipo R: `add` `sub` `sll` `srl` `sra` `and` `or` `xor` `slt` `sltu`

Ejemplo: `add x1, x2, x3` → x1 = x2 + x3.

1. **EX:** la ALU opera con dato 1 (rs1) y dato 2 (rs2). ALUSrc = 0. ALU control elige la operación con funct3 y el bit 30: `sub` y `sra` tienen el bit 30 en 1, `add` y `srl` en 0.
2. **MEM:** no hace nada.
3. **WB:** el resultado de la ALU se escribe en rd. MemtoReg = ALU, RegWrite = 1.

Para tener en cuenta: en los shifts el monto son solo los 5 bits bajos de rs2. `slt` compara con signo y `sltu` sin signo; ambos dejan 1 o 0 en rd.

### Tipo I aritméticas: `addi` `andi` `ori` `xori` `slti` `sltiu` `slli` `srli` `srai`

Ejemplo: `addi x1, x2, 20` → x1 = x2 + 20.

1. **EX:** la ALU opera con dato 1 (rs1) y el inmediato. ALUSrc = 1.
2. **MEM:** no hace nada.
3. **WB:** igual que tipo R.

Para tener en cuenta: `addi` no tiene variante de resta, así que ALU control **no** debe mirar el bit 30 (es parte del inmediato). En `srai` sí hay que mirarlo, para distinguirlo de `srli`. `sltiu` extiende el inmediato con signo y después compara sin signo.

### Loads: `lb` `lh` `lw` `lbu` `lhu`

Ejemplo: `lw x1, 8(x2)` → x1 = Memoria\[x2 + 8\].

1. **EX:** la ALU suma dato 1 (rs1, la base) + inmediato (el desplazamiento) = dirección. ALUSrc = 1, la ALU siempre suma.
2. **MEM:** se lee la memoria de datos en esa dirección. MemRead = 1.
3. **WB:** el dato leído se escribe en rd. MemtoReg = memoria, RegWrite = 1.

Para tener en cuenta: funct3 indica el tamaño y la extensión. `lb` y `lh` extienden con signo, `lbu` y `lhu` con ceros. Los 2 bits bajos de la dirección dicen qué byte o media palabra de la palabra leída se usa. Es la instrucción que causa el riesgo load-use en el pipeline.

### Stores: `sb` `sh` `sw`

Ejemplo: `sw x1, 8(x2)` → Memoria\[x2 + 8\] = x1.

1. **EX:** la ALU calcula la dirección igual que en los loads. ALUSrc = 1.
2. **MEM:** se escribe dato 2 (rs2) en la memoria de datos. MemWrite = 1.
3. **WB:** no hace nada. RegWrite = 0.

Para tener en cuenta: el libro lo resume como “igual que un load, pero la memoria escribe y no se escribe el banco de registros”. Ojo con los nombres: en el store el registro con el dato es **rs2** (en `sw x1, 8(x2)`, x1 es rs2 y x2 es rs1). `sb` y `sh` escriben solo 1 o 2 bytes, sin pisar el resto de la palabra.

### Branches: `beq` `bne`

Ejemplo: `beq x1, x2, etiqueta` → si x1 == x2, PC = PC + desplazamiento.

1. **EX:** la ALU resta dato 1 − dato 2 y activa Zero si son iguales. En paralelo, el sumador de saltos calcula PC + inmediato (el PC es el de la instrucción de salto, no PC + 4).
2. **Decisión:** PCSrc = Branch AND Zero. Si se toma, el PC pasa a ser el destino.
3. **MEM y WB:** no hacen nada. RegWrite = 0, MemWrite = 0.

Para tener en cuenta: `bne` necesita invertir la condición (salta cuando Zero = 0). El libro solo tiene `beq`, así que hay que agregar una señal o usar funct3 para elegir. En el pipeline, si el salto se toma hay que descartar (flush) las instrucciones que entraron detrás.

> **En el TP no se usa Zero:** `beq` y `bne` se resuelven con un comparador de igualdad dedicado (`rs1 == rs2`, con los operandos después del forwarding), separado de la ALU, y la ALU no tiene salida Zero. Donde esta guía dice Zero (la condición de salto, la tabla resumen y la de extensiones), en el TP es la salida de ese comparador, y en `beq`/`bne` la ALU no hace la resta. El motivo está en [`decisiones.md` §3.1](decisiones.md#31-condición-de-salto-comparador-dedicado-sin-zero-en-la-alu).

### `lui`

Ejemplo: `lui x1, 0x12345` → x1 = 0x12345000.

1. **EX:** el inmediato de formato U (20 bits altos, 12 bajos en 0) tiene que llegar a rd sin cambios. Opciones: que la ALU haga `0 + inmediato` (operando A = 0 con un mux) o una operación “pasar B”.
2. **MEM:** no hace nada.
3. **WB:** se escribe en rd. RegWrite = 1.

Para tener en cuenta: no lee ningún registro (los bits donde estaría rs1 son parte del inmediato), así que la unidad de forwarding y la de riesgos no deben tratarla como si usara rs1.

### `jal`

Ejemplo: `jal x1, etiqueta` → x1 = PC + 4; PC = PC + desplazamiento.

1. **EX:** el sumador de saltos calcula PC + inmediato (formato J). El salto se toma **siempre**.
2. **MEM:** no hace nada.
3. **WB:** se escribe **PC + 4** en rd (la dirección de retorno). RegWrite = 1.

Para tener en cuenta: el mux de WB necesita una tercera entrada (PC + 4), que tiene que viajar por todos los latches hasta WB. Con rd = x0 sirve como salto incondicional sin guardar retorno.

### `jalr`

Ejemplo: `jalr x1, 0(x2)` → x1 = PC + 4; PC = (x2 + 0) con el bit 0 en 0.

1. **EX:** el destino es rs1 + inmediato (no PC + inmediato), y se pone el bit 0 en 0. Se puede calcular con la ALU (ALUSrc = 1, suma) o con un sumador aparte. El salto se toma siempre.
2. **MEM:** no hace nada.
3. **WB:** igual que `jal`: PC + 4 en rd.

Para tener en cuenta: el mux PCSrc necesita una tercera fuente (destino calculado desde rs1). Como depende de un registro, rs1 puede necesitar forwarding.

### HALT

No es una instrucción de RV32I: la definen ustedes. Con la codificación elegida, la unidad de control activa una señal de parada que congela el PC; las instrucciones anteriores siguen hasta WB para que el pipeline quede vacío, como pide la consigna.

## Tablas resumen

### Qué componente usa cada clase de instrucción

PC, memoria de instrucciones, sumador PC + 4 y la lectura del banco de registros los usan todas, así que no figuran. ✓ = lo usa; — = no lo usa.

| Clase | Lee rs1 | Lee rs2 | ImmGen (formato) | ALU hace | Sumador de saltos | Memoria de datos | Escribe rd con |
| --- | :-: | :-: | :-: | --- | :-: | :-: | --- |
| Tipo R | ✓ | ✓ | — | la operación (funct3 + bit 30) | — | — | resultado ALU |
| Tipo I aritméticas | ✓ | — | I | la operación (funct3; bit 30 solo en `srai`) | — | — | resultado ALU |
| Loads | ✓ | — | I | suma (dirección) | — | lee | dato leído |
| Stores | ✓ | ✓ | S | suma (dirección) | — | escribe | — |
| `beq` / `bne` | ✓ | ✓ | B | resta (compara con Zero) | ✓ | — | — |
| `lui` | — | — | U | pasa el inmediato | — | — | resultado ALU |
| `jal` | — | — | J | — | ✓ | — | PC + 4 |
| `jalr` | ✓ | — | I | suma (destino) | — | — | PC + 4 |

### Señales de control por clase

Las cuatro primeras filas son las de la figura 4.18 del libro (con `lw`/`sw` en lugar de `ld`/`sd`). El resto son una propuesta: el libro no las define y su codificación final la deciden ustedes en la Fase 2. X = no importa.

| Clase | RegWrite | ALUSrc | MemRead | MemWrite | Dato a rd (MemtoReg) | Branch | Jump | ALUOp |
| --- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| Tipo R | 1 | 0 | 0 | 0 | ALU | 0 | 0 | 10 (usar funct) |
| Loads | 1 | 1 | 1 | 0 | memoria | 0 | 0 | 00 (sumar) |
| Stores | 0 | 1 | 0 | 1 | X | 0 | 0 | 00 (sumar) |
| `beq` | 0 | 0 | 0 | 0 | X | 1 | 0 | 01 (restar) |
| `bne` | 0 | 0 | 0 | 0 | X | 1 | 0 | 01 (restar) |
| Tipo I aritméticas | 1 | 1 | 0 | 0 | ALU | 0 | 0 | otro código (usar funct3) |
| `lui` | 1 | 1 | 0 | 0 | ALU | 0 | 0 | otro código (pasar B) |
| `jal` | 1 | X | 0 | 0 | PC + 4 | 0 | 1 | X |
| `jalr` | 1 | 1 | 0 | 0 | PC + 4 | 0 | 1 | 00 (sumar) |

Con las instrucciones del TP, MemtoReg deja de ser de 1 bit: necesita 3 opciones (ALU, memoria, PC + 4). Lo mismo pasa con la selección del próximo PC (PC + 4, PC + inmediato, rs1 + inmediato) y con ALUOp, que necesita más de 2 bits o una decodificación más rica en ALU control para distinguir tipo R de tipo I.

## Qué tener en cuenta en el TP

El datapath de la figura 4.11 alcanza para 7 instrucciones; para las 32 de la consigna hay que extenderlo en estos puntos.

| Extensión | Por qué instrucciones | Dónde |
| --- | --- | --- |
| Mux de WB de 3 entradas (ALU, memoria, PC + 4) | `jal`, `jalr` | WB; PC + 4 viaja por todos los latches |
| Mux de próximo PC de 3 entradas (PC + 4, PC + inm, rs1 + inm con bit 0 en 0) | `jal`, `jalr` | IF, con la decisión desde EX |
| Condición de salto invertible | `bne` | Lógica de PCSrc (Branch + funct3 + Zero) |
| Operando A en 0 u operación “pasar B” | `lui` | Mux antes de la ALU o en ALU control |
| Generador de inmediatos con 5 formatos | I, S, B, U, J | ID |
| ALU con `sll`, `srl`, `sra`, `xor`, `slt`, `sltu` | Tipo R e I | EX (la ALU del TP1/TP2 adaptada) |
| ALU control que distinga tipo R de tipo I | `addi` vs `add`/`sub`, `srai` | EX |
| Memoria de datos con tamaño y extensión | `lb` `lh` `lbu` `lhu` `sb` `sh` | MEM, usando funct3 |
| Señal de parada | HALT | Unidad de control y PC |
| Puerto de escritura en memoria de instrucciones | Carga del programa por UART | IF, desde la Debug Unit |

### Checklist

- [ ] La unidad de control genera las señales de la tabla para las 32 instrucciones + HALT.
- [ ] RegWrite no tiene efecto con rd = x0 (el banco nunca escribe x0).
- [ ] ALU control ignora el bit 30 en las I aritméticas salvo en `srai`.
- [ ] En los stores, el dato a escribir es rs2 (dato 2), no el resultado de la ALU.
- [ ] El destino de salto usa el PC de la propia instrucción de salto, no PC + 4.
- [ ] PC + 4 llega hasta WB para `jal` y `jalr`.
- [ ] `jalr` pone en 0 el bit 0 del destino.
- [ ] La unidad de forwarding y la de riesgos solo comparan rs1/rs2 cuando la instrucción realmente los usa (columnas “Lee rs1” y “Lee rs2” de la tabla resumen).
- [ ] Cada clase de instrucción tiene al menos un programa de prueba que pasa por su camino completo.

## Fuentes

- Patterson & Hennessy, *Computer Organization and Design — RISC-V Edition*, secciones 4.3 (construcción del datapath, figuras 4.5 a 4.11) y 4.4 (control, figuras 4.16 a 4.21). En el Project “Arqui”.
- Consigna “TRABAJO FINAL 2026” (lista de instrucciones a implementar). En el Project “Arqui”.
