%{
  #include "header.h"
  #include "helpers.h"
  #include "libtds.h"
  #include "libgci.h"
  #include <string.h>
%}

%code requires {
  #include "libgci.h"
}

%union {
  int cte;
  int tipo;
  int dir;
  int desp;
  int ref;
  TIPO_ARG pos;

  struct constante {
    int cte;
    int desp;
    int tipo;
  } constante;

  struct bloque {
    TIPO_ARG ret;
    int tipo;
  } bloque;

  struct expre {
    TIPO_ARG pos;
    int tipo;
  } expre;

  struct param {
    int ref;
    int desp;
  } param;

  int token;

  char *iden;
}

// CONSTANTES
%token <cte> FALSE_ TRUE_
%token INT_ BOOL_

// OPERADORES ARITMÉTICOS
%token <token> MAS_ MENOS_ POR_ DIV_

// OPERADORES LÓGICOS
%token <token> MAYOR_ MENOR_ MAYORIGUAL_ MENORIGUAL_ IGUAL_ DESIGUAL_
%token <token> NOT_ AND_ OR_

// OTROS OPERADORES
%token ASIG_

// PARÉNTESIS
%token PARA_ PARC_
// CORCHETES
%token CORA_ CORC_
// LLAVES
%token LLAVA_ LLAVC_

// ESTRUCTURAS DE CONTROL
%token FOR_ IF_ ELSE_ RETURN_

// SWITCH
%token SWITCH_ GREATER_ EQUAL_ LESS_

// FUNCIONES BUILT-IN
%token READ_ PRINT_ 

// TOKENS MISCELÁNEOS
%token <iden> IDEN_
%token <cte> CTE_
%token PUNTCOMA_ COMA_ 

%type <constante> const

%type <tipo> tipoSimp
%type <expre> expre expreOP
%type <expre> expreLogic expreIgual expreRel expreAd expreMul expreUna expreSufi
%type <token> opUna opMul opAd opRel opIgual opLogic
%type <tipo> paramAct listParamAct


%type <ref> paramForm
%type <param> listParamForm
%type <bloque> bloque

%type <desp> declaVar declaVarLocal

%%
programa:
        {
          niv = 0; // nivel global
          dvar = 0;
          si = 0;
          cargaContexto(niv);

          // crea etiqueta por rellenar en este punto
          $<dir>$ = creaLans(si);
          emite(INCTOP, SIN_ARG, SIN_ARG, RELLENO);
        }
        { 
          // necesita el `si` (siguiente instrucción) para saber a que punto tiene que volver durante la compilación.
          $<dir>$ = creaLans(si);
          emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO);
        }
        listDecla
        {
          if (verTdS) mostrarTdS();

          SIMB s = obtTdS("main");
          if (s.t == T_ERROR) {
            yyerror("NO HAY UNA FUNCIÓN `main`");
          } else {
           // Excepcionalmente, guardamos ls dirección base de la función donde iría el desplazamiento.
            completaLans($<dir>2, crArgEtq(s.d));
          }
          completaLans($<dir>1, crArgEnt(dvar));
        }
        ;

listDecla: decla
         | listDecla decla
         ;

decla: declaVar
     | declaFunc
     ;

const: CTE_
     {
       $$ = (struct constante){ .cte = $1, .tipo = T_ENTERO, .desp = creaVarTemp() }; 
       emite(EASIG, crArgEnt($1), SIN_ARG, crArgPos(niv, $$.desp));
     }
     | TRUE_
     {
       $$ = (struct constante){ .cte = $1, .tipo = T_LOGICO, .desp = creaVarTemp() }; 
       emite(EASIG, crArgEnt($1), SIN_ARG, crArgPos(niv, $$.desp));
     }
     | FALSE_
     {
       $$ = (struct constante){ .cte = $1, .tipo = T_LOGICO, .desp = creaVarTemp() }; 
       emite(EASIG, crArgEnt($1), SIN_ARG, crArgPos(niv, $$.desp));
     }
     ;

tipoSimp: BOOL_ { $$ = T_LOGICO; }
        | INT_ { $$ = T_ENTERO; }
        ;

declaVar: tipoSimp IDEN_ PUNTCOMA_
        {
          $$ = dvar; // el incremento ya se hace en el if, no llamamos a creaVarTemp

          if (insTdS($2, VARIABLE, $1, niv, dvar, REF_SIMPLE)) {
            dvar += TALLA_TIPO_SIMPLE;
          } else {
            yyerrorf("Identificador <%s> repetido", $2);
          }
        }
        | tipoSimp IDEN_ ASIG_ const PUNTCOMA_
        {
          $$ = dvar; // el incremento ya se hace en el if, no llamamos a creaVarTemp

          comprueba_tipo("declaVar", $1, $4.tipo);

          if (insTdS($2, VARIABLE, $1, niv, dvar, REF_SIMPLE)) {
            dvar += TALLA_TIPO_SIMPLE;
          } else {
            yyerrorf("Identificador <%s> repetido", $2);
          }

          emite(EASIG, crArgPos(niv, $4.desp), SIN_ARG, crArgPos(niv, $$));
        }
        | tipoSimp IDEN_ CORA_ CTE_ CORC_ PUNTCOMA_
        {
          // dvar es, en este punto, la dirección base del array.
          $$ = dvar; // el incremento ya se hace en el if, no llamamos a creaVarTemp

          int elems = $4;
          if (elems == 0) {
            yyerror("La talla del array debe ser superior a 0");
            elems = 0;
          }

          // reserva espacio para los elementos dado su tipo.
          int ref = insTdA($1, elems);

          if (insTdS($2, VARIABLE, T_ARRAY, niv, dvar, ref)) {
            dvar += TALLA_TIPO_SIMPLE * elems;
          } else {
            yyerrorf("Identificador <%s> repetido", $2);
          }
        }
        ;

declaVarLocal: { $$ = 0; }
             | declaVarLocal declaVar { $$ = $1 + $2; } // esto no tiene sentido pero no se usa so who cares
             ;

listParamForm: tipoSimp IDEN_ 
			       { 
			         $$.ref = insTdD(-1, $1);
				       $$.desp = -(TALLA_SEGENLACES + TALLA_TIPO_SIMPLE);
				       if (!insTdS($2, PARAMETRO, $1, niv, $$.desp, REF_SIMPLE)) {
                 yyerrorf("Identificador de parámetro <%s> repetido", $2);
               }
			       }
			       | tipoSimp IDEN_ COMA_ listParamForm
			       {
               // Según el PDF:
               // "La información de los parámetros se insertará en la TdS en orden inverso a su declaración."
               // Es decir, tenemos que insertar primero en la TdS el último parámetro que veamos,
               // que es lo que conseguimos poniendo la acción semántica que inserta en el TdS DESPUÉS
               // de la recursión que causa listParamForm.
			         $$.desp = $4.desp - TALLA_TIPO_SIMPLE;
			         $$.ref = insTdD($4.ref, $1);
			         if (!insTdS($2, PARAMETRO, $1, niv, $$.desp, REF_SIMPLE)) {
                 yyerrorf("Identificador de parámetro <%s> repetido", $2);
               }
			       }
			       ;

paramForm: { $$ = insTdD(-1, T_VACIO); }
         | listParamForm { $$ = $1.ref; } 
         ;

bloque: LLAVA_ declaVarLocal listInst RETURN_ expre PUNTCOMA_ LLAVC_
      {
        $$.ret = $5.pos;
        $$.tipo = $5.tipo;
      }
      ;

declaFunc: tipoSimp IDEN_ 
		     {
	       		niv = 1; // nivel local de la función
				$<desp>$ = dvar;
	       		dvar = 0;
	       		cargaContexto(niv);
	 	     } 
		     PARA_ paramForm PARC_ 
		     {
		       // NOTA: De forma excepcional, dado que (aparentemente) no se usa en ningún punto
		       // el dvar de la función, añadimos la instrucción base de la función (si),
		       // porque nos hace falta para la generación de código.
		       // Si algo peta durante la compilación, es perfectamente posible que sea esto.
		       if (!insTdS($2, FUNCION, $1, niv - 1, si, $5)) {
		       	 yyerrorf("Identificador de función <%s> repetido", $2);
		       }

           // guarda en la pila el FP del llamador (función)
           emite(PUSHFP, SIN_ARG, SIN_ARG, SIN_ARG);
           // actualiza el FP
           emite(FPTOP, SIN_ARG, SIN_ARG, SIN_ARG); // FP = TOP

           // reserva espacio para el área de datos. se rellena con `dvar`, no con `si`
           $<dir>$ = creaLans(si); // area_datos = creaLans
           emite(INCTOP, SIN_ARG, SIN_ARG, RELLENO);

		     }
		     bloque 
		     {
		       INF inf = obtTdD(-1); // información de la función actual
		       if (inf.tipo != T_ERROR && $8.tipo != T_ERROR && inf.tipo != $8.tipo) {
		         yyerrorf("El tipo de retorno en <%s> no coincide con su declaración", $2);
		       }

           // CLEANUP AL ACABAR LA FUNCIÓN
           
           // Indica cuanto espacio debemos reservar para los datos.
           // DESP viene de dvar, que se ha ido actualizando en bloque.
           // Esto hay que hacerlo antes de recuperar dvar, lógicamente.
           completaLans($<dir>7, DESP);

           // Guardar valor de retorno.
           // Hay que prestar atención a la arquitectura de la máquina virtual mvm:
           // - El FP apunta al *final* de los enlaces de control
           // - Justo debajo de los enlaces de control, está el segmento de parámetros
           // - Debajo del segmento de parámetros, está la dirección de retorno
           int desp_retorno = -(
             TALLA_SEGENLACES + // segmento de enlaces de control
             inf.tsp +          // *talla* del segmento de parámetros
             TALLA_TIPO_SIMPLE  // talla del valor de retorno
           );
           // Asigna el valor de retorno al bloque reservado para él.
           emite(EASIG, $8.ret, SIN_ARG, crArgPos(niv, desp_retorno));

           emite(TOPFP, SIN_ARG, SIN_ARG, SIN_ARG); // TOP = FP
           // Recupera el FP anterior (liberar pila)
           emite(FPPOP, SIN_ARG, SIN_ARG, SIN_ARG); 

           // Emitir FIN si es "main" y RETURN en caso contrario
           if (strcmp($2, "main") == 0) {
             emite(FIN, SIN_ARG, SIN_ARG, SIN_ARG);
           } else {
             emite(RET, SIN_ARG, SIN_ARG, SIN_ARG);
           }

		       // Mostrar información, descargar contexto y recuperar niv y dvar.
		       if (verTdS) mostrarTdS();
		       descargaContexto(niv);
		       niv = 0;
			   dvar = $<desp>3;
		     }
         ;

listInst:
        | listInst inst
        ;

inst: LLAVA_ listInst LLAVC_ 
    | instExpre
    | instEntSal
    | instSelec
    | instIter
    | instSwitch
    ;

instSwitch: SWITCH_ IDEN_ LLAVA_
          {
            SIMB s = obtTdS($2);
            if (s.t == T_ERROR) {
              yyerrorf("Identificador <%s> no declarado", $2);
            } else if (s.t != T_ENTERO || s.ref != REF_SIMPLE) {
              yyerror("El identificador del switch debe ser de tipo entero");
            }
            $<dir>$ = creaLans(si);
            emite(EMEN, crArgPos(s.n, s.d), crArgEnt(0), RELLENO);
          }
          {
            SIMB s = obtTdS($2);
            $<dir>$ = creaLans(si);
            emite(EMAY, crArgPos(s.n, s.d), crArgEnt(0), RELLENO);
          }
          {
            SIMB s = obtTdS($2);
            $<dir>$ = creaLans(si);
            emite(EIGUAL, crArgPos(s.n, s.d), crArgEnt(0), RELLENO);

            completaLans($<dir>4, crArgEtq(si)); // completa salto en EMEN
          }
          Less
          {
            $<dir>$ = creaLans(si);
            emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO);
            completaLans($<dir>5, crArgEtq(si)); // completa salto en EMAY
          }
          Equal
          {
            $<dir>$ = creaLans(si);
            emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO);
            completaLans($<dir>6, crArgEtq(si)); // completa salto en EIGUAL
          }
          Greater LLAVC_
          {
            completaLans(fusionaLans($<dir>8, $<dir>10), crArgEtq(si));
          }
          ;

Less: LESS_ inst
    ;

Equal: EQUAL_ inst
     ;

Greater: GREATER_ inst
       ;

instExpre: expre PUNTCOMA_
         | PUNTCOMA_
         | error PUNTCOMA_
         ;

instEntSal: READ_ PARA_ IDEN_ PARC_ PUNTCOMA_
          {
            SIMB s = obtTdS($3);
            if (s.t == T_ERROR) {
              yyerrorf("Identificador <%s> no declarado", $3);
            } else if (s.t != T_ENTERO || s.ref != REF_SIMPLE) {
              yyerror("El identificador del read debe ser de tipo entero");
            } else {
              emite(EREAD, SIN_ARG, SIN_ARG, crArgPos(s.n, s.d));
            }
          }
          | PRINT_ PARA_ expre PARC_ PUNTCOMA_
          {
			      comprueba_tipo("instEntSal", T_ENTERO, $3.tipo);
			      emite(EWRITE, SIN_ARG, SIN_ARG, $3.pos);
          }
          ;

instSelec: IF_ PARA_ expre
         {
           if ($3.tipo != T_ERROR && $3.tipo != T_LOGICO){
             yyerror("La expresión del 'if' debe ser lógica");
           }

           int etq_else = creaLans(si);
           emite(EIGUAL, $3.pos, crArgEnt(0), RELLENO); // relleno es eq_else
           $<dir>$ = etq_else;
         }
         PARC_ inst ELSE_
         {
           int etq_else = $<dir>4;
           int etq_fin = creaLans(si);
           emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO); // relleno es etq_fin

           completaLans(etq_else, SIGINST);
           $<dir>$ = etq_fin;
         }
         inst
         {
           int etq_fin = $<dir>8;
           completaLans(etq_fin, SIGINST);
         }
         ;

instIter: FOR_ PARA_ expreOP PUNTCOMA_
        {
          $<dir>$ = si; // $5: inicio condición
        }
        expre
        {
          if ($6.tipo != T_ERROR && $6.tipo != T_LOGICO) {
            yyerrorf("La expresión del 'for' debe ser lógica, pero es %s", string_tipo[$6.tipo]);
          }
          $<dir>$ = creaLans(si); // $7: si true -> cuerpo
          emite(EIGUAL, $6.pos, crArgEnt(1), RELLENO);
        }
        {
          $<dir>$ = creaLans(si); // $8: si false -> fin
          emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO);
        }
        PUNTCOMA_
        {
          $<dir>$ = si; // $10: inicio incremento
        }
        expreOP PARC_
        {
          emite(GOTOS, SIN_ARG, SIN_ARG, crArgEtq($<dir>5)); // volver a condición
          completaLans($<dir>7, SIGINST);                    // cuerpo empieza aquí
        }
        inst
        {
          emite(GOTOS, SIN_ARG, SIN_ARG, crArgEtq($<dir>10)); // ir a incremento
          completaLans($<dir>8, SIGINST);                     // fin del for
        }
        ;

expreOP:  {$$ = (struct expre) { .pos = SIN_ARG, .tipo = T_VACIO };}
       | expre {
          if ($1.tipo != T_ERROR && $1.tipo != T_ENTERO && $1.tipo != T_LOGICO){
            yyerrorf("La 'expreOP' del for debe ser de tipo simple, pero es %s", string_tipo[$1.tipo]);
            $$.tipo = T_ERROR;
          } else {
            $$.tipo = $1.tipo;
          }

          $$.pos = $1.pos;
       }
       ;

expre: expreLogic { $$ = $1; }
     | IDEN_ ASIG_ expre
     {
       SIMB s = obtTdS($1);
       if (s.t == T_ERROR) {
         yyerrorf("Identificador <%s> no declarado", $1);
       } else {
         comprueba_tipo("expre", s.t, $3.tipo);
       }

       $$.pos = crArgPos(s.n, s.d);
       $$.tipo = s.t;
       // Asigna el valor que contiene expr
       emite(EASIG, $3.pos, SIN_ARG, $$.pos);
     }
     | IDEN_ CORA_ expre CORC_ ASIG_ expre
     {
       SIMB s = obtTdS($1);
       if (s.t == T_ERROR) {
         yyerrorf("Identificador <%s> no declarado", $1);
       } else if (s.t != T_ARRAY) {
         yyerrorf("<%s> no es de tipo T_ARRAY", $1);
       } else {
         if ($3.tipo != T_ENTERO) {
           yyerrorf("El subíndice de <%s> debe ser un entero", $1);
         }

         DIM d = obtTdA(s.ref);
         if ($6.tipo != d.telem) {
           yyerrorf("<%s> es un %s[], se ha intentado asignar un %s",
             $1,
             string_tipo[d.telem],
             string_tipo[$6.tipo]
           );
         }
       }

       // NOTA: No sabemos el valor de expre en este punto,
       // porque puede ser un `const` (sabemos su valor)
       // o otra cosa (no sabemos su valor).
       // DIM d = obtTdA(s.ref);
       // if ($3 == 0 || $3 >= d.nelem) {
       //   yyerror("El subíndice de %s es %d, debe estar en el rango (0..%d)", $1, $3, d.nelem);
       // }

       // en C, las asignaciones devuelven el valor que asignan
       $$.tipo = $6.tipo;
       $$.pos = $6.pos;

       // Emitir asignación de a posición de vector
       emite(EVA, crArgPos(s.n, s.d), $3.pos, $$.pos);
     }
     ;

expreLogic: expreIgual { $$ = $1; }
          | expreLogic opLogic expreIgual
          {
            comprueba_tipo_l("expreLogic", T_LOGICO, $1.tipo);
            comprueba_tipo_r("expreLogic", T_LOGICO, $3.tipo);

            $$.tipo = T_LOGICO;
            $$.pos = crArgPos(niv, creaVarTemp());

            switch ($2) {
              case AND_:
                // implementamos el AND como multiplicación de valores incluidos en {0,1}
                emite(EMULT, $1.pos, $3.pos, $$.pos);
                break;
              case OR_:
                // implementamos el OR como suma de valores incluidos en {0,1}...
                emite(ESUM, $1.pos, $3.pos, $$.pos);
                // ... y lo acotamos de nuevo a {0,1}
                emite_asigna_bool(EMAYEQ, $$.pos, crArgEnt(1), $$.pos);
                break;
            }
          }
          ;

expreIgual: expreRel { $$ = $1; }
          | expreIgual opIgual expreRel
          {
            // expreIgual puede ser tipo entero si viene de expreRel,
            // o tipo lógico por por expreRel o la segunda producción.
            comprueba_tipo_simple_l("exprIgual", $1.tipo);

            // expreRel puede ser tipo entero si viene de expreAd,
            // o tipo lógico por la segunda producción.
            comprueba_tipo_simple_r("exprIgual", $3.tipo);

            if ($1.tipo != $3.tipo) {
              yyerror("Sólo se pueden comparar dos expresiones con el mismo tipo");
            }

            $$.tipo = T_LOGICO;
            $$.pos = crArgPos(niv, creaVarTemp());

            int op;
            switch ($2) {
              case IGUAL_: op = EIGUAL; break;
              case DESIGUAL_: op = EDIST; break;
            }

            emite_asigna_bool(op, $1.pos, $3.pos, $$.pos);
          }
          ;

expreRel: expreAd { $$ = $1; }
        | expreRel opRel expreAd
        {
          // NOTA: Si consideramos que se pueden comparar
          // dos bool también, habría que cambiar esto.
          comprueba_tipo_l("expreRel", T_ENTERO, $1.tipo);
          comprueba_tipo_r("expreRel", T_ENTERO, $3.tipo);

          $$.tipo = T_LOGICO;
          $$.pos = crArgPos(niv, creaVarTemp());

          int op;
          switch ($2) {
            case MAYOR_: op = EMAY; break;
            case MENOR_: op = EMEN; break;
            case MAYORIGUAL_: op = EMAYEQ; break;
            case MENORIGUAL_: op = EMENEQ; break;
          }

          emite_asigna_bool(op, $1.pos, $3.pos, $$.pos);
        }
        ;

expreAd: expreMul { $$ = $1; }
       | expreAd opAd expreMul
       {
         comprueba_tipo_l("expreAd", T_ENTERO, $1.tipo);
         comprueba_tipo_r("expreAd", T_ENTERO, $3.tipo);

         $$.tipo = T_ENTERO;
         $$.pos = crArgPos(niv, creaVarTemp());

         int op;
         switch($2) {
           case MAS_: op = ESUM; break;
           case MENOS_: op = EDIF; break;
         }

         emite(op, $1.pos, $3.pos, $$.pos);
       }
       ;

expreMul: expreUna { $$ = $1; }
        | expreMul opMul expreUna
        {
          comprueba_tipo_l("expreMul", T_ENTERO, $1.tipo);
          comprueba_tipo_r("expreMul", T_ENTERO, $3.tipo);

          $$.tipo = T_ENTERO;
          $$.pos = crArgPos(niv, creaVarTemp());

          switch ($2) {
            case POR_:
              emite(EMULT, $1.pos, $3.pos, $$.pos);
              break;
            case DIV_:
              // Si el segundo operando es 0,
              // asignamos 0 a res en lugar de dividir.
              int div_0 = creaLans(si);
              emite(EIGUAL, $3.pos, crArgEnt(0), RELLENO);
              emite(EDIVI, $1.pos, $3.pos, $$.pos); // si no es 0, divide

              int fin_div = creaLans(si);
              emite(GOTOS, SIN_ARG, SIN_ARG, RELLENO);
              completaLans(div_0, SIGINST);

              emite(EASIG, crArgEnt(0), SIN_ARG, $$.pos); // si es 0, asigna 0
              completaLans(fin_div, SIGINST);
              break;
          }
        }
        ;

expreUna: expreSufi { $$ = $1; }
        | opUna expreUna
        {
          int t_op = $1 == NOT_ ? T_LOGICO : T_ENTERO;
          // expreUna puede ser ENTERO (+/- expreUna)
          // o LOGICO (! expreUna)
          comprueba_tipo("expreUna", t_op, $2.tipo);
          $$.tipo = t_op;

          switch ($1) {
            case MAS_:
              // en este caso no hay que hacer nada, +x == x
              $$.pos = $2.pos; 
              break;
            case MENOS_:
              // cambio de signo
              $$.pos = crArgPos(niv, creaVarTemp());
              emite(ESIG, $2.pos, SIN_ARG, $$.pos);
              break;
            case NOT_:
              // Cambia el 1 a 0 y el 0 a 1.
              $$.pos = crArgPos(niv, creaVarTemp());
              // Usamos la resta 1 - x.
              // - Si x == 0 → 1
              // - Si x == 1 → 0
              // Si por algún motivo el número no es 0 o 1, no irá bien.
              emite(EDIF, crArgEnt(1), $2.pos, $$.pos);
          }
        }
        ;

expreSufi: const { $$ = (struct expre) {.pos = crArgPos(niv, $1.desp), .tipo = $1.tipo}; }
         | PARA_ expre PARC_ { $$ = $2; }
         | IDEN_
         {
           SIMB s = obtTdS($1);
           if (s.t == T_ERROR) {
             yyerrorf("<%s> no ha sido declarado", $1);
           }

           $$.pos = crArgPos(s.n, s.d);
           $$.tipo = s.t;
         }
         | IDEN_ CORA_ expre CORC_
         {
           SIMB s = obtTdS($1);

           if (s.t == T_ERROR) {
             yyerrorf("<%s> no ha sido declarado", $1);
             $$.tipo = T_ERROR;
           } else if (s.t != T_ARRAY) {
             yyerrorf("<%s> debería ser un T_ARRAY, pero es un %s", $1, string_tipo[s.t]);
             $$.tipo = T_ERROR;
           } else {
            DIM d = obtTdA(s.ref);
            if ($3.tipo != T_ENTERO) {
              yyerror("El subíndice debe ser T_ENTERO");
            }
            $$.tipo = d.telem;
           }

           // Sacar valor del vector
           $$.pos = crArgPos(niv, creaVarTemp());
           emite(EAV, crArgPos(s.n, s.d), $3.pos, $$.pos);
         }
         | IDEN_
         {
           // Inicializa valor de retorno: Crea variable temporal y reserva espacio.
           $<pos>$ = crArgPos(niv, creaVarTemp());
           // el valor de retorno siempre es un tipo simple
           emite(INCTOP, SIN_ARG, SIN_ARG, crArgEnt(TALLA_TIPO_SIMPLE));
         }
         PARA_ paramAct PARC_
		     {
           // añade ya el valor semántico heredado, lo usamos al final del bloque
		       $$.pos = $<pos>2; 

           SIMB s = obtTdS($1);
           INF inf = obtTdD(s.ref);

           if (s.t == T_ERROR) {
             yyerrorf("<%s> no ha sido declarado", $1);
             $$.tipo = T_ERROR;
           } else if (s.ref == -1 || s.t == T_ARRAY) {
             // NOTA: Si $1 es el nombre de una variable ya insertada en la TdS,
             // s.t no es T_ERROR pero s.ref es -1. En ese caso, obtTdD devuelve
             // el INF de LA FUNCIÓN ACTUAL (caller).
             // Del mismo modo, $1 podría ser un T_ARRAY, en cuyo caso s.ref no
             // será -1, pero no será válido.
             yyerrorf("<%s> no es una función", $1);
             $$.tipo = T_ERROR;
           } else {
             if (inf.tipo == T_ERROR) {
               yyerrorf("ALGO HA IDO MAL: %s es una función, pero no está en la TdD.", $1);
               $$.tipo = T_ERROR;
             } else if (!cmpDom(s.ref, $4)) {
               yyerrorf("Error en los parámetros de la llamada a <%s>", $1);
               $$.tipo = T_ERROR;
             } else {
               $$.tipo = inf.tipo;
             }
           }


           // Llamada a la función.
           // Excepcionalmente, guardamos ls dirección base de la función donde iría el desplazamiento.
           emite(CALL, SIN_ARG, SIN_ARG, crArgEtq(s.d));

           // Desapilar el segmento de parámetros
           emite(DECTOP, SIN_ARG, SIN_ARG, crArgEnt(inf.tsp));

           // Desapilar y asignar el valor de retorno
           emite(EPOP, SIN_ARG, SIN_ARG, $$.pos);
         }
         ;

listParamAct: expre
            {
              $$ = insTdD(-1, $1.tipo);
              emite(EPUSH, SIN_ARG, SIN_ARG, $1.pos);
            }
            | expre
            {
              // Es aquí, en el caller, donde se hace la reserva de espacio para los parámetros.
              // Para que las variables se vean bien según lo que hemos añadido en el TdS (orden inverso a la declaración),
              // teniendo en cuenta que miraremos, uno a uno, los parámetros desde el FP (empezando tras la dir. de retorno)
              // hacia abajo, debemos insertarlas de forma que el último que insertemos (que será el que primero esté en el TdS),
              // sea el último parámetro.
              // 
              // En resumidas cuentas, para la memoria reservada por el caller (que crece hacia arriba),
              // encaje con lo que se ha ido rellenando en el TdS (que crece hacia abajo), se deben insertar
              // en orden inverso. Por eso en este caso hacemos la reserva en un bloque semántico ANTERIOR a la
              // recursión que produce listParamAct.
              emite(EPUSH, SIN_ARG, SIN_ARG, $1.pos);
            }
            COMA_ listParamAct
            {
              $$ = insTdD($4, $1.tipo);
            }
            ;

paramAct: { $$ = insTdD(-1, T_VACIO); }
        | listParamAct { $$ = $1; }
        ;

opUna: MAS_ { $$ = $1; }
     | MENOS_ { $$ = $1; }
     | NOT_ { $$ = $1; }
     ;

opMul: POR_ { $$ = $1; }
     | DIV_ { $$ = $1; }
     ;
opAd: MAS_ { $$ = $1; }
    | MENOS_ { $$ = $1; }
    ;

opRel: MAYOR_ { $$ = $1; }
     | MENOR_ { $$ = $1; }
     | MAYORIGUAL_ { $$ = $1; }
     | MENORIGUAL_ { $$ = $1; }
     ;

opIgual: IGUAL_ { $$ = $1; }
       | DESIGUAL_ { $$ = $1; }
       ;

opLogic: AND_ { $$ = $1; }
       | OR_ { $$ = $1; }
       ;
%%
