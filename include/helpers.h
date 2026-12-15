#ifndef _HELPERS_H
#define _HELPERS_H

#include <stdbool.h>
#include "libgci.h"

#define MAX_YYERRORF_CHARS 1024

#define SIN_ARG crArgNul()
#define RELLENO SIN_ARG
#define SIGINST crArgEtq(si)
#define DESP    crArgEnt(dvar)


extern const char *string_tipo[];

// yyerror con formato estilo printf
void yyerrorf(const char *format, ...);

// Lanza un error formateado si `t_esperado != t_obtenido`.
bool comprueba_tipo(char * expr, int t_esperado, int t_obtenido);

// Lanza un error formateado si `t_esperado != t_obtenido`.
// Para el lado izquierdo de expresiones binarias.
bool comprueba_tipo_l(char * expr, int t_esperado, int t_obtenido);

// Lanza un error formateado si `t_esperado != t_obtenido`.
// Para el lado derecho de expresiones binarias.
bool comprueba_tipo_r(char * expr, int t_esperado, int t_obtenido);

// Lanza un error formateado si el tipo no es T_LOGICO o T_BOOL.
// Para el lado izquierdo de expresiones binarias.
bool comprueba_tipo_simple_l(char * expr, int tipo);

// Lanza un error formateado si el tipo no es T_LOGICO o T_BOOL.
// Para el lado derecho de expresiones binarias.
bool comprueba_tipo_simple_r(char * expr, int tipo);

bool comprueba_tipo_simple(int tipo);

// Emite un conjunto de instrucciones que Asigna 1 si [arg1 op_salto arg2]
// tiene éxito (efectúa salta) y 0 si no.
void emite_asigna_bool(int op_salto, TIPO_ARG arg1, TIPO_ARG arg2, TIPO_ARG res);

#endif // _HELPERS_H
