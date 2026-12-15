#include "helpers.h"
#include "header.h"
#include "libtds.h"
#include "libgci.h"
#include <stdio.h>
#include <stdarg.h>

// Traduce los tipos de libtds.h a strings
const char *string_tipo[] = {
  "T_VACIO",
  "T_ENTERO",
  "T_LOGICO",
  "T_ARRAY",
  "T_ERROR"
};

void yyerrorf(const char *restrict format, ...) {
  static char buf[MAX_YYERRORF_CHARS] = "";
  va_list args;
  // inicializa lista de argumentos (empiezan a partir de format)
  va_start(args, format);
  // printf, pero inserta en buf y toma una va_list
  vsnprintf(buf, sizeof(buf), format, args);
  // man vsnprintf dice que esa función no llama a va_end, se hace a mano
  va_end(args);

  yyerror(buf);
}

bool comprueba_tipo_pref(char *pref, char *extra, int t_esperado, int t_obtenido) {
  if (t_esperado == t_obtenido) return true;

  yyerrorf(
    "%s%s → Esperaba %s -- %s obtenido",
    pref,
    extra,
    string_tipo[t_esperado],
    string_tipo[t_obtenido]
  );

  return false;
}

bool comprueba_tipo(char * expr, int t_esperado, int t_obtenido) {
  return comprueba_tipo_pref(expr, "", t_esperado, t_obtenido);
}

bool comprueba_tipo_l(char * expr, int t_esperado, int t_obtenido) {
  return comprueba_tipo_pref(expr, " (lhs)", t_esperado, t_obtenido);
}

bool comprueba_tipo_r(char * expr, int t_esperado, int t_obtenido) {
  return comprueba_tipo_pref(expr, " (rhs)", t_esperado, t_obtenido);
}

bool comprueba_tipo_simple_pref(char * pref, char * extra, int tipo) {
  if (tipo == T_LOGICO || tipo == T_ENTERO) return true;

  yyerrorf(
    "%s%s → Esperaba %s o %s -- %s obtenido",
    pref,
    extra,
    string_tipo[T_LOGICO],
    string_tipo[T_ENTERO],
    string_tipo[tipo]
  );

  return false;
}

bool comprueba_tipo_simple_l(char * expr, int tipo) {
  return comprueba_tipo_simple_pref(expr, " (lhs)", tipo);
}

bool comprueba_tipo_simple_r(char * expr, int tipo) {
  return comprueba_tipo_simple_pref(expr, " (rhs)", tipo);
}

int reconcilia_tipos(int tipo_a, int tipo_b) {
  int tipo;

  if (tipo_a == tipo_b) {
    // Si ambos lados tienen el mismo tipo, le damos ese tipo.
    tipo = tipo_a;
  } else {
    if (tipo_a != T_ERROR && tipo_b != T_ERROR) {
      // Si tienen tipo distinto y sin error, le damos tipo T_ERROR.
      tipo = T_ERROR;
    } else {
      // Si tienen tipo distinto y uno de ellos es T_ERROR,
      // le damos el tipo del que no es error.
      tipo = tipo_a == T_ERROR ? tipo_b : tipo_a;
    }
  }

  return tipo;
}

void emite_asigna_bool(int op_salto, TIPO_ARG arg1, TIPO_ARG arg2, TIPO_ARG res) {
  // Asigna 1, inicialmente, a la variable temporal
  emite(EASIG, crArgEnt(1), SIN_ARG, res);
  // Rellenaremos a futuro la etiqueta que se salta la asignación a 0
  int eti_fin = creaLans(si);
  // Si la operación de relación tiene éxito, nos saltamos la asignación a 0
  emite(op_salto, arg1, arg2, RELLENO);
  // Si la operación no tiene éxito, el salto no se efectúa, y se
  // ejecuta esta instrucción en código intermedio, que asigna 0.
  emite(EASIG, crArgEnt(0), SIN_ARG, res);
  // Rellenamos la etiqueta de salto.
  completaLans(eti_fin, SIGINST);
}
