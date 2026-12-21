## Requisitos

- `make`
- `gcc`
- `flex`
- `bison`

**Archlinux**
```bash
sudo pacman -S base-devel
```

**Ubuntu**
```bash
sudo apt install -S build-essential flex bison
```

## Compilación

Compilación con `make`.

```bash
# mostrar ayuda
make help

# compilar
make compile

# borrar artefactos de compilación
make clean
```

`make` sólo recompila si se han detectado cambios en el proyecto, por lo que se han habilitado dos comandos para recompilar forzosamente `lexer.l` y `rules.y` y ver si `flex` o `bison` (respectivamente) lanzan algún error.

```bash
make rules

make lexer # también re-ejecuta `make rules`
```

## Testeo

**Requiere que `python` esté instalado.**

*Por el momento, sólo hay soporte para tests del analizador léxico y sintáctico, que están en el directorio `tests/corpus`*

Los tests se añaden como ficheros en el directorio `corpus`, los cuales empiezan con un comentario **en la primera línea** que indica el número de errores esperado después de el último `:`.

```c
// Ejemplo de manipulacion de funciones: 10 errores
```

Si el comentario no existe o no indica el número de errores, se asume que el número de errores esperado es 0.

```bash
make test
```

Este comando mostrará los resultados del test y los guardará en el fichero `.test.log`.

***Si no se han producido cambios desde la última vez que se ejecutaron los tests, `make test` no hará nada. En ese caso, se puede mirar directamente el `.test.log`***

Los tests de los que se obtenga el resultado esperado, estarán marcados con un 🟩, y los que no con un 🟥.

## Autores

- Alejandro Amor Torres
- Alejandro Antelo Fashoro
- César Marqués Jiménez
- Carlos Nácher Abeledo

## Notas

### Parte 1: Analizador léxico y sintáctico.

**Reales vs parámetros**

Por culpa de ambigüedad entre `listParamAct` (que usa comas para separar parámetros) y la definición de las constantes reales (que usa comas para los decimales).

```bash
# NO FUNCIONA
echo "int main() { suma(a,2); return 0; }" | ./bin/main /dev/stdin

# FUNCIONA (espacio añadido)
# Parece que el espacio elimina la ambigüedad entre IDEN(a) COMA_ ENTERO(2) y IDEN(a) REAL(,2)
echo "int main() { suma(a, 2); return 0; }" | ./bin/main /dev/stdin
```

**Operaciones unarias en la asignación**

La definición de `declaVar` es:

```yacc
declaVar: tipoSimp IDEN_ PUNTCOMA_
        | tipoSimp IDEN_ ASIG_ const PUNTCOMA_
        | tipoSimp IDEN_ CORA_ CTE_ CORC_ PUNTCOMA_
        ;
```

Por lo que al declarar variables, en el lado derecho de la asignación, **sólo se pueden utilizar constantes**, es decir, constantes numéricas (el token `CTE_`), `true` o `false`.

Como, de acuerdo a la especificación, las constantes numéricas no pueden incluir el símbolo, expresiones como `int x = -1;` no son válidas, mientras que `int main() { x = -1; return 0; }` sí que lo es porque la asignación, a diferencia de la declaración, sí que permite cualquier tipo de expresión (unarias incluidas).

Esto parece ser un efecto secundario de que el lenguaje, originalmente, no admitía expresiones de ningún tipo, pero si admitía que las constantes numéricas tuviesen signo. En algún punto se cambió esto último, pero siguen sin admitirse expresiones de ningún tipo, ni siquiera las unarias.

Lo más probable es que esto no sea un problema y los profesores lo hayan tenido en cuenta en sus tests, pero a saber.

**¿Identificador o resta?**

Las expresiones (`expre`) pueden contener, entre otras cosas, un identificador o cualquier número de expresiones binarias, las cuales pueden contener a su vez identificadores. Por ejemplo, `valor + 2 * x` es una expresión que contiene operaciones binarias e identificadores, y `valor` es una expresión que sólo contiene un identificador.

El problema es que el símbolo `-` se puede usar para la resta o como carácter válido dentro de un identificador. Los siguientes son (a priori) identificadores válidos:

- `x`
- `x-`
- `x-y`
- `x-y-z`

Los dos últimos son indistinguibles de `x - y` y `x - y - z` si quitamos el espaciado. En ningún momento requerimos que haya espaciado entre expresiones, por lo que no podemos saber si `x-y` es una resta o un identificador.

Ahora mismo, el analizador parece interpretarlo como un identificador, dado el siguiente ejemplo:

```bash
# read sólo permite identificadores, debe fallar
echo "int main() { read(x+y); return 0; }" | ./bin/main /dev/stdin

# aquí funciona (lo interpreta como identificador)
echo "int main() { read(x-y); return 0; }" | ./bin/main /dev/stdin

# aquí falla otra vez por el espaciado
echo "int main() { read(x - y); return 0; }" | ./bin/main /dev/stdin
```

No hay ningún caso en el que sólo se permitan expresiones que no incluyan identificadores, así que de momento no es particularmente problemático. Será más problemático cuando hagamos el análisis semántico y todos los pasos del compilador que vienen después.

### Parte 2: Analizador semántico

**Valores semánticos de los tokens**

En `lexer.l`, además de definir cómo se forman los tokens, podemos definir los **valores semánticos** que van a tener.

El valor semántico de un token se define en `yylval.valor`, donde valor es el tipo de valor semántico que hemos definido en la `%union` de `rules.y`.

Normalmente, calcularemos el valor semántico a partir del texto que corresponde al token, que se puede obtener mediante la variable `yytext`.

Ahora la macro `yield(x)` acepta como segundo argumento un bloque o línea arbitraria en C.

Podemos aprovechar esta macro para establecer los valores semánticos de los distintos tokens. Por ejemplo, para la constante:

```c
yield(CTE_, yylval.cte = atoi(yytext));
// más o menos equivalente a...
yylval.cte = atoi(yytext);
yield(CTE_);
```

**Asignar el tipo de valor semántico a un token o regla**

**No debemos** asignar un valor semántico **sin definir** primero qué valores semánticos existen y cuál de esos se le asigna al token / regla.

Los valores semánticos disponibles se asignan mediante `%union`, que es idéntica una `union` en C. Por ejemplo:

```yacc
%union {
  int cte;
  char * iden;
}
```

De entre esos valores semánticos, debemos indicarle a `bison` cual va a usar nuestro token o regla.
- Regla: `%type tipo_valor regla1 regla2 ...`
- Token: `%token tipo_valor token1 token2 ...`

Por ejemplo:

```yacc
%token <cte> FALSE_ TRUE_ INT_ BOOL_
%type <cte> bool
```

*Sólo asignar un tipo por ítem, así que si hacen falta múltiples se debe usar un `struct`.*

Este tipo de dato es el que se usará cuando hacemos referencia al ítem en la EDTS.

```yacc
bool: TRUE_  { $$ = $1; } // $$ y $1 son cte
    | FALSE_ { $$ = $1; } // $$ y $1 son cte
    ;
```

`$$` es el valor semántico de la parte izquierda de la producción. Nunca vale nada, y sólo usaremos para darle el valor semántico a dicha producción. **Sólo se puede asignar valor a `$$` en la última acción semántica**

*El valor semántico de los tokens **debe darse** en `lexer.l`.*

**Recuperación de errores**

Por defecto, cuando lanzamos un `yyerror` no detenemos el flujo del programa, si no que intentamos restaurarlo a un estado que permita que todo siga funcionando (en medida de lo posible) **como si no hubiese ocurrido un error** en primer lugar.

Esto nos permite captar también los errores subsecuentes.

Por ejemplo, en `expreMul`, si uno de los dos operandos no es de tipo entero tenemos un error. Sin embargo, deberíamos devolver `T_ENTERO` para permitir que el resto de producciones que usan `expreMul`, que esperan que sea un entero, puedan funcionar (o devolver sus propios errores).

Así conseguimos que el siguiente ejemplo lance un sólo error, y no más de 4.
```c
int a = (true * 2) + 2 - 4;
```

## Parte 3

**TIPO_ARG**

`valor` todo lo que necesita uno (ej: todo lo que usa `TIPO_ARG`) es el `si`. Se incrementa solo al hacer `completaLans` y `emite`.
^^^^^^^^ (No entiendo esta línea pero me da miedo preguntar) 

Se pueden crear valores `TIPO_ARG` usando las funciones de ayuda:
- `crArgEtq(valor)`: Crea `TIPO_ARG` de tipo `ARG_ETIQUETA` (`E`) con `.valor = valor`. La macro `SIGINST` crea una etiqueta con el valor de `si`.
- `crArgEnt(valor)`: Crea `TIPO_ARG` de tipo `ARG_ENTERO` (`I`) con `.valor = valor`. La macro `DESP` crea un entero con el valor de `dvar`.
- `crArgPos(nivel, valor)`: Crea `TIPO_ARG` de tipo `ARG_POSICION` (`P`) con `.valor = valor`. Recibe un parámetro `nivel` que a qué es relativa la posición: `0` (global) o `1` (local).
- `crArgNul()`: Crea `TIPO_ARG` de tipo `ARG_NULO`, sin `.valor`. También se puede usar las macro `SIN_ARG` y `RELLENO`.

*Las `ARG_POSICION` son relativas al FP si son locales, y relativas al origen de la pila (es decir, absolutas) si son globales.*

**Valor semántico para los bloques de código**

Podemos asignarle un valor semántico a los bloques de código entre `{ }`. Es necesario indicar su tipo (de entre los existentes en `%union`) mediante `<mi_tipo>`.

```yacc
regla: { $<mi_tipo>$ = 1; } otra_regla { $$ = $<mi_tipo>1; }
```

**Lans**

A menudo necesitaremos etiquetas (direcciones a instrucciones) de las que no se disponen en el bloque de acciones semánticas actual.

Para obtener esas etiquetas, usamos dos funciones: `creaLans` y `completaLans`, las dos disponibles en `libgci.h`:
- `creaLans(int dir)`: Devuelve un puntero (de mentirijilla) a una etiqueta cuyo valor deberá ser rellenado en otro punto del código con `completaLans`. **El parámetro** debe ser la dirección en la que se hará el relleno, que normalmente será la instrucción siguiente a este `creaLans`, que se obtiene con **la variable global `si`**.
- `completaLans(int x, TIPO_ARG arg)`: "Rellena" el puntero (de mentirijilla) `x` con el valor de `arg`.

Después de un `creaLans`, emitiremos una instrucción. Esa instrucción tiene que tener vacío el argumento que rellenaría `completaLans`. Para diferenciar este caso de un argumento vacío normal, propongo usar la *macro `SIN_ARG` para los argumentos vacíos y `RELLENO` para el argumento a rellenar*.

```c
dir_main = creaLans(si);
emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO);
...
completaLans(dir_main, SIGINST);
```

**Profezó tengo una duda**
En la producción de programa, primero se coloca la instrucción (con lans) de reserva de memoria para las variables globales. Inmediatamente después se coloca la instrucción (de nuevo con lans) de GOTOS para ir a main. Ahora bien: ¿Qué hacemos si una variable global se inicializa en su declaración? Por ejemplo:

```c
int x = 2;
int main() {...etc}
```

Tal y como está planteada la cosa ahora mismo, el compilador le reservará un espacio, pero no guardará el valor asignado.

**Obtener la dirección base de una función llamada**

Durante el análisis semántico, los valores `niv` (o `n`) y `desp` (o `d`) de la TdS no los usamos para nada.

Para la generación de código necesitamos una forma de obtener la dirección base de una función cualquiera, dado su nombre.

Por tanto, y de forma excepcional, se ha decidido reemplazar el parámetro `desp` del `insTdS` en `declaFunc`, que antes recibía el valor de la variable global `dvar`, por el valor de la variable global `si` que indica la siguiente instrucción.

Es decir, **sólo para las funciones**, `desp`/`d` no representa el desplazamiento, sinó su dirección base.

*Este cambio asume que las librerías no usan el `desp` para nada. **Es posible que esta asunción sea incorrecta.***
