/*****************************************************************************/
/**  Definiciones de constantes y estructuras usadas en la libreria, junto  **/
/**  con los perfiles de las funciones de ayuda para la GCI.                **/
/**                     Jose Miguel Benedi, 2024-2025 <jbenedi@dsic.upv.es> **/
/*****************************************************************************/
/*****************************************************************************/
#ifndef _LIBGCI_H
#define _LIBGCI_H

/********* Constantes para el tipo de los argumentos de las instrucciones 3D */
#define ARG_ENTERO    0    /* (I) Argumento de tipo entero (valor entero)     */
#define ARG_POSICION  1    /* (P) Argumento de tipo posición (nivel y desp.)  */
#define ARG_ETIQUETA  2    /* (E) Argumento de tipo etiqueta (dirección)      */
#define ARG_NULO      3    /* Argumento vacio / nulo                          */

/********************************* Instrucciones del Codigo Tres Direcciones */
/* Operaciones aritmeticas
 * res -> I, arg1/arg2 -> I/P */
#define ESUM          0    /* Suma: res = arg1 + arg2                         */
#define EDIF          1    /* Resta: res = arg1 - arg2                        */
#define EMULT         2    /* Multiplicacion: res = arg1 * arg2               */
#define EDIVI         3    /* Division entera: res = arg1 / arg2              */
#define RESTO         4    /* Resto de la division entera: res = arg1 % arg2  */
#define ESIG          5    /* Cambio de signo: res = -arg1                    */
#define EASIG         6    /* Asignacion: res = arg1                          */

/* Operaciones de salto
 * res -> E, arg1/arg2 -> I/P */
#define GOTOS         7    /* Salto incondicional a la etiqueta res           */
#define EIGUAL        8    /* Si arg1 == arg2, salto a res                    */
#define EDIST         9    /* Si arg1 != arg2, salto a res                    */
#define EMEN         10    /* Si arg1 < arg2, salto a res                     */
#define EMAY         11    /* Si arg1 > arg2, salto a res                     */
#define EMAYEQ       12    /* Si arg1 >= arg2, salto a res                    */
#define EMENEQ       13    /* Si arg1 <= arg2, salto a res                    */

/* Operaciones con direccionamiento relativo (vectores)
 * res -> P, arg1 -> P, arg2 -> I/P */
#define EAV          14    /* Asigna elem. de vector a var.: res = arg1[arg2] */
#define EVA          15    /* Asigna var. a elem. de vector: arg1[arg2] = res */

/* Operaciones de entrada/salida */
#define EREAD        16    /* Lectura por entrada estandar sobre arg1 (P)     */
#define EWRITE       17    /* Escritura por salida estandar de arg1 (I/P)     */

/* Operaciones de llamada y control de ejecucion */
#define FIN          18    /* Fin de la ejecucion del programa                */
#define RET          19    /* Desapila dir. de retorno y salta a dicha dir.   */
#define CALL         20    /* Apila dir. de retorno y transfiere control a res*/

/* Operaciones de manejo de pila de Registros de Activacion (RA) */
#define EPUSH        21    /* Apila arg1 (I/P) en la cima de la pila          */
#define EPOP         22    /* Desapila la cima de la pila y la deposita en res*/
#define PUSHFP       23    /* Apila el puntero de frame (fp) en la cima       */
#define FPPOP        24    /* Desapila la cima y la deposita en el fp         */
#define FPTOP        25    /* El fp apunta a la misma posicion que la cima    */
#define TOPFP        26    /* La cima de la pila apunta a la misma pos. que fp*/
#define INCTOP       27    /* Inc. la cima de la pila en res posiciones (I)   */
#define DECTOP       28    /* Dec. la cima de la pila en res posiciones (I)   */

/*************************** Variables globales de uso en todo el compilador */
extern int si;             /* Siguiente posicion libre: desplazamiento en el  */
                           /* Segmento de Codigo (definida en libgci)         */

/*****************************************************************************/
typedef struct tipo_arg /****** Estructura para los argumentos del codigo 3D */
{              
  int tipo;      /* Tipo del argumento: entero, posicion, etiqueta o nulo    */
  int nivel;     /* Nivel del bloque (local o global) en caso de posicion    */
  int val;       /* Valor argumento: entero, desplazamiento, etiqueta o nulo */
}TIPO_ARG;

/*************** Funciones para crear los argumentos de las instrucciones 3D */

/* Crea el argumento de una instruccion tres direcciones de tipo nulo.       */
TIPO_ARG crArgNul () ;

/* Crea el argumento de una instruccion tres direcciones de tipo entero 
   con la informacion de la constante entera dada en "valor".                */
TIPO_ARG crArgEnt (int valor) ;

/* Crea el argumento de una instruccion tres direcciones de tipo etiqueta 
   con la informacion de la direccion dada en "valor".                       */
TIPO_ARG crArgEtq (int valor) ;

/* Crea el argumento de una instruccion tres direcciones de tipo posicion 
   con la informacion del nivel "n" (global o local) y del desplazamiento 
   relativo al segmento correspondiente en "valor".                          */
TIPO_ARG crArgPos (int n, int valor) ;

/******************************** Funciones para la manipulacion de las LANS */

/* Crea una lista de argumentos no satisfechos (LANS) para una instruccion
   incompleta cuya direccion es "d" y devuelve su referencia.                */
int creaLans (int d);

/* Fusiona dos listas de argumentos no satisfechos cuyas referencias
   son "x" e "y" y devuelve la referencia de la lista fusionada.             */
int fusionaLans (int x, int y);

/* Completa con el argumento "arg" el campo "res" de todas las instrucciones 
   incompletas de la lista "x".                                              */
void completaLans (int x, TIPO_ARG arg);

/*************** Funciones para facilitar la tarea de generacion de codigo */

/* Crea una instruccion tres direcciones con el codigo de operacion "cop" y 
   los argumentos "arg1", "arg2" y "res", y la pone en la siguiente posicion 
   libre (indicada por "si") del Segmento de Codigo. A continuacion, 
   incrementa "si".                                                          */
void emite (int cop, TIPO_ARG arg1, TIPO_ARG arg2, TIPO_ARG res);

/* Crea una variable temporal de tipo simple (TALLA_TIPO_SIMPLE = 1), en el 
   segmento de variables (indicado por "dvar") y devuelve su desplazamiento 
   relativo. A continuacion, incrementa "dvar".                              */
int creaVarTemp ();

/* Vuelca (en modo texto) el codigo generado en un fichero cuyo nombre es el 
   del fichero de entrada con la extension ".c3d". Siempre debe realizarse si 
   no se han detectado errores durante la compilacion.                       */
void volcarCodigo(char *nom) ;

#endif  /* _LIBGCI_H */
/*****************************************************************************/
