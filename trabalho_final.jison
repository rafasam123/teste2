/* ========================================================================== */
/* GRAMÁTICA COMPLETA: C-Like Compiler (Com Árvore Visual)      */
/* ========================================================================== */

%{
    // --- Estruturas de Dados Globais ---
    var tabelaSimbolos = [];
    var assignmentASTs = [];
    var intermediateCodes = [];
    var _tempCount = 0;

    // --- Funções Auxiliares ---

    // Adiciona símbolo à tabela
    function addSymbol(name, type) {
        var exists = tabelaSimbolos.find(function(s) { return s.name === name; });
        if (!exists) {
            tabelaSimbolos.push({ name: name, type: type || 'var' });
        }
    }

    // Gera novo temporário (t1, t2, ...)
    function newTemp() {
        _tempCount++;
        return 't' + _tempCount;
    }

    // Emite instrução de 3 endereços (TAC)
    function emit(op, arg1, arg2, result) {
        intermediateCodes.push({ op: op, arg1: arg1, arg2: arg2, result: result });
    }

    // Cria nó da AST
    function newNode(kind, props) {
        var n = { kind: kind };
        for (var k in (props||{})) n[k] = props[k];
        return n;
    }

    // Gera código (recursivo) percorrendo a AST
    function gen(node) {
        if (!node) return null;
        switch (node.kind) {
            case 'int':
            case 'float':
            case 'string':
            case 'char':
                return node.value;
            case 'id':
                return node.name;
            case 'binary': {
                var l = gen(node.left);
                var r = gen(node.right);
                var t = newTemp();
                emit(node.op, l, r, t);
                return t;
            }
            case 'assign': {
                var rhs = gen(node.right);
                var lhs = (node.left.kind === 'id') ? node.left.name : null;
                if (lhs) {
                    emit('=', rhs, null, lhs);
                    return lhs;
                } else {
                    var t = newTemp();
                    emit('=', rhs, null, t);
                    return t;
                }
            }
            default:
                return null;
        }
    }

    // --- NOVA FUNÇÃO: Desenha a Árvore Visualmente ---
    function printAsciiTree(node, prefix, isTail) {
        if (!node) return;
        prefix = prefix || "";
        if (isTail === undefined) isTail = true;

        // Define o texto a ser exibido para cada nó
        var label = "";
        switch(node.kind) {
            case 'assign': label = "ATT (=)"; break;
            case 'binary': label = "OP (" + node.op + ")"; break;
            case 'id':     label = "VAR (" + node.name + ")"; break;
            case 'int':    label = "INT (" + node.value + ")"; break;
            case 'float':  label = "FLOAT (" + node.value + ")"; break;
            default:       label = node.kind;
        }

        // Imprime a linha atual com os conectores
        console.log(prefix + (isTail ? "└── " : "├── ") + label);

        // Prepara os filhos (Left e Right)
        var children = [];
        if (node.left) children.push(node.left);
        if (node.right) children.push(node.right);

        // Recursão para os filhos
        for (var i = 0; i < children.length; i++) {
            var isLastChild = (i === children.length - 1);
            var childPrefix = prefix + (isTail ? "    " : "│   ");
            printAsciiTree(children[i], childPrefix, isLastChild);
        }
    }
%}

/* ========================================================================== */
/* ANALISADOR LÉXICO                               */
/* ========================================================================== */
%lex
%%

\s+                             {/* ignorar espaços */}
"//".* {/* ignorar linha comentário */}
"/*"[\s\S]*?"*/"                {/* ignorar bloco comentário */}

"#include"                      return 'INCLUDE';
"#define"                       return 'DEFINE';
\<[a-zA-Z0-9_\.]+\>             return 'HEADER';

"int"                           return 'INT';
"float"                         return 'FLOAT';
"double"                        return 'DOUBLE';
"char"                          return 'CHAR';
"void"                          return 'VOID';
"struct"                        return 'STRUCT';
"union"                         return 'UNION';
"enum"                          return 'ENUM';
"signed"                        return 'SIGNED';
"unsigned"                      return 'UNSIGNED';
"long"                          return 'LONG';
"short"                         return 'SHORT';
"const"                         return 'CONST';
"volatile"                      return 'VOLATILE';
"register"                      return 'REGISTER';
"return"                        return 'RETURN';
"sizeof"                        return 'SIZEOF';

"if"                            return 'IF';
"else"                          return 'ELSE';
"while"                         return 'WHILE';
"do"                            return 'DO';
"for"                           return 'FOR';
"switch"                        return 'SWITCH';
"case"                          return 'CASE';
"break"                         return 'BREAK';
"default"                       return 'DEFAULT';

"->"                            return 'ARROW';
"++"                            return 'INC';
"--"                            return 'DEC';
"&&"                            return 'AND';
"||"                            return 'OR';
"=="                            return 'EQ';
"!="                            return 'NE';
"<="                            return 'LE';
">="                            return 'GE';
"+="                            return 'ADD_ASSIGN';
"-="                            return 'SUB_ASSIGN';
"*="                            return 'MUL_ASSIGN';
"/="                            return 'DIV_ASSIGN';
"<<"                            return 'LSHIFT';
">>"                            return 'RSHIFT';
"("                             return '(';
")"                             return ')';
"["                             return '[';
"]"                             return ']';
"{"                             return '{';
"}"                             return '}';
";"                             return ';';
","                             return ',';
":"                             return ':';
"..."                           return 'ELLIPSIS';
"."                             return '.';
"="                             return '=';
"*"                             return '*';
"+"                             return '+';
"-"                             return '-';
"/"                             return '/';
"%"                             return '%';
"!"                             return '!';
"&"                             return '&';
"|"                             return '|';
"^"                             return '^';
"<"                             return '<';
">"                             return '>';

\"(\\.|[^\\"])*\"               return 'STRING_LIT';
\'(\\.|[^\\'])*\'               return 'CHAR_LIT';

[a-zA-Z_][a-zA-Z0-9_]* return 'ID';
[0-9]+\.[0-9]+                  return 'FLOAT_LIT';
[0-9]+                          return 'INT_LIT';

<<EOF>>                         return 'EOF';
.                               return 'INVALID';

/lex

/* ========================================================================== */
/* PRECEDÊNCIA E ASSOCIATIVIDADE                        */
/* ========================================================================== */

%nonassoc LOWEST
%nonassoc LOW_PRIORITY_REDUCE
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE

%left ','
%right '=' ADD_ASSIGN SUB_ASSIGN MUL_ASSIGN DIV_ASSIGN
%left OR
%left AND
%left '|'
%left '^'
%left '&'
%left EQ NE
%left '<' '>' LE GE
%left LSHIFT RSHIFT
%left '+' '-'
%left '*' '/' '%'
%right '!' '~' INC DEC SIZEOF
%left '(' ')' '[' ']' '.' ARROW

%start programa

/* ========================================================================== */
/* REGRAS GRAMATICAIS                                */
/* ========================================================================== */
%%

programa
    : elementos_globais EOF
    {
        // --- RELATÓRIO FINAL ---
        console.log('\n=============================================================');
        console.log('                 RELATÓRIO DO COMPILADOR');
        console.log('=============================================================\n');

        // 1. IMPRIMIR TABELA DE SÍMBOLOS
        console.log('>>> 1. TABELA DE SÍMBOLOS');
        if (tabelaSimbolos.length === 0) {
            console.log("   (Vazia)");
        } else {
            console.table(tabelaSimbolos);
        }
        console.log('\n-------------------------------------------------------------\n');

        // 2. IMPRIMIR CADA ÁRVORE DE ATRIBUIÇÃO (AST VISUAL)
        console.log('>>> 2. AST POR ATRIBUIÇÃO (Visual)');
        if (assignmentASTs.length === 0) {
            console.log("   (Nenhuma atribuição encontrada)");
        } else {
            assignmentASTs.forEach(function(ast, i){
                console.log('\n[Atribuição #' + (i+1) + ']');
                // CHAMA A NOVA FUNÇÃO VISUAL AQUI
                printAsciiTree(ast);
            });
        }
        console.log('\n-------------------------------------------------------------\n');

        // 3. IMPRIMIR CÓDIGO INTERMEDIÁRIO (TAC)
        console.log('>>> 3. CÓDIGO INTERMEDIÁRIO (TAC)');
        if (intermediateCodes.length === 0) {
            console.log("   (Nenhum código gerado)");
        } else {
            var formattedTAC = intermediateCodes.map(function(code, index) {
                return {
                    '#': index + 1,
                    'Op': code.op,
                    'Arg1': (code.arg1 !== null && code.arg1 !== undefined) ? code.arg1 : "_",
                    'Arg2': (code.arg2 !== null && code.arg2 !== undefined) ? code.arg2 : "_",
                    'Result': (code.result !== null && code.result !== undefined) ? code.result : "_"
                };
            });
            console.table(formattedTAC);
        }
        console.log('\n=============================================================\n');
    }
    ;

elementos_globais
    : elementos_globais elemento_global
    | elemento_global
    ;

elemento_global
    : diretiva_pre
    | definicao_funcao
    | declaracao_global ';'
    ;

diretiva_pre
    : INCLUDE HEADER
    | DEFINE ID expressao
    ;

declaracao_global
    : declaracao_variavel
    | definicao_struct
    | definicao_union
    | definicao_enum
    | prototipo_funcao
    ;

declaracao_variavel
    : especificadores_tipo lista_declaradores
    { 
        if ($2 && $2.length) {
            for (var i=0; i<$2.length; i++) {
                addSymbol($2[i], "var");
            }
        }
    }
    ;

especificadores_tipo
    : modificadores tipo_base
    | tipo_base
    | modificadores
    ;

modificadores
    : modificador modificadores
    | modificador
    ;

modificador
    : SIGNED | UNSIGNED | LONG | SHORT | CONST | VOLATILE | REGISTER
    ;

tipo_base
    : INT | FLOAT | DOUBLE | CHAR | VOID
    | STRUCT ID
    | UNION ID
    | ENUM ID
    ;

definicao_struct : STRUCT ID '{' lista_campos '}' ;
definicao_union  : UNION ID '{' lista_campos '}' ;
definicao_enum   : ENUM ID '{' lista_enum '}' ;

lista_campos
    : lista_campos declaracao_variavel ';'
    | declaracao_variavel ';'
    ;

lista_enum
    : lista_enum ',' ID
    | ID
    | lista_enum ',' ID '=' INT_LIT
    | ID '=' INT_LIT
    ;

lista_declaradores
    : declarador { $$ = Array.isArray($1) ? $1 : ($1?[$1]:[]); }
    | lista_declaradores ',' declarador { $$ = $1.concat(Array.isArray($3)?$3:($3?[$3]:[])); }
    ;

declarador
    : ponteiro declarador_direto { $$ = $2; }
    | declarador_direto { $$ = $1; }
    ;

ponteiro
    : '*'
    | '*' ponteiro
    ;

declarador_direto
    : ID { $$ = $1; }
    | '(' declarador ')' { $$ = $2; }
    | declarador_direto '[' expressao ']'  { $$ = $1; }
    | declarador_direto '[' ']'            { $$ = $1; }
    | declarador_direto '=' inicializador { $$ = $1; }
    ;

inicializador
    : expressao
    | '{' lista_inicializadores '}'
    | '{' lista_inicializadores ',' '}'
    ;

lista_inicializadores
    : inicializador
    | lista_inicializadores ',' inicializador
    ;

prototipo_funcao
    : especificadores_tipo declarador_funcao
    ;

definicao_funcao
    : especificadores_tipo declarador_funcao bloco
    ;

declarador_funcao
    : ponteiro ID '(' parametros ')'
    | ID '(' parametros ')'
    ;

parametros
    : lista_parametros
    | /* vazio */
    ;

lista_parametros
    : parametro
    | lista_parametros ',' parametro
    ;

parametro
    : especificadores_tipo declarador
    | especificadores_tipo
    ;

bloco
    : '{' lista_statements '}'
    | '{' '}'
    ;

lista_statements
    : statement
    | lista_statements statement
    ;

statement
    : declaracao_variavel ';'
    | expressao ';'
    | IF '(' expressao ')' statement %prec LOWER_THAN_ELSE
    | IF '(' expressao ')' statement ELSE statement
    | WHILE '(' expressao ')' statement
    | DO bloco WHILE '(' expressao ')' ';'
    | FOR '(' expressao_opt ';' expressao_opt ';' expressao_opt ')' statement
    | SWITCH '(' expressao ')' bloco_switch
    | RETURN expressao ';'
    | RETURN ';'
    | BREAK ';'
    | bloco
    | ';'
    ;

expressao_opt
    : expressao
    | declaracao_variavel
    | /* vazio */
    ;

bloco_switch : '{' lista_cases '}' ;

lista_cases
    : case_item
    | lista_cases case_item
    ;

case_item
    : CASE expressao ':' lista_statements
    | CASE expressao ':'
    | DEFAULT ':' lista_statements
    | DEFAULT ':'
    ;

/* --- Expressões --- */

expressao
    : atribuicao
    ;

atribuicao
    : logico_or %prec LOWEST { $$ = $1; }
    
    // =
    | logico_or '=' atribuicao { 
        $$ = newNode('assign',{ left:$1, right:$3 }); 
        assignmentASTs.push($$); 
        gen($$); 
    }
    // +=
    | logico_or ADD_ASSIGN atribuicao { 
        var op = '+'; 
        var rhs = newNode('binary',{ op: op, left: $1, right: $3 }); 
        $$ = newNode('assign',{ left:$1, right: rhs }); 
        assignmentASTs.push($$); 
        gen($$); 
    }
    // -=
    | logico_or SUB_ASSIGN atribuicao { 
        var op = '-'; 
        var rhs = newNode('binary',{ op: op, left: $1, right: $3 }); 
        $$ = newNode('assign',{ left:$1, right: rhs }); 
        assignmentASTs.push($$); 
        gen($$); 
    }
    // *=
    | logico_or MUL_ASSIGN atribuicao { 
        var op = '*'; 
        var rhs = newNode('binary',{ op: op, left: $1, right: $3 }); 
        $$ = newNode('assign',{ left:$1, right: rhs }); 
        assignmentASTs.push($$); 
        gen($$); 
    }
    // /=
    | logico_or DIV_ASSIGN atribuicao { 
        var op = '/'; 
        var rhs = newNode('binary',{ op: op, left: $1, right: $3 }); 
        $$ = newNode('assign',{ left:$1, right: rhs }); 
        assignmentASTs.push($$); 
        gen($$); 
    }
    ;

logico_or
    : logico_and { $$ = $1; }
    | logico_or OR logico_and { $$ = newNode('binary',{ op: '||', left: $1, right: $3 }); }
    ;

logico_and
    : igualdade { $$ = $1; }
    | logico_and AND igualdade { $$ = newNode('binary',{ op: '&&', left: $1, right: $3 }); }
    ;

igualdade
    : relacional { $$ = $1; }
    | igualdade EQ relacional { $$ = newNode('binary',{ op: '==', left: $1, right: $3 }); }
    | igualdade NE relacional { $$ = newNode('binary',{ op: '!=', left: $1, right: $3 }); }
    ;

relacional
    : aditiva { $$ = $1; }
    | relacional '<' aditiva { $$ = newNode('binary',{ op: '<', left: $1, right: $3 }); }
    | relacional '>' aditiva { $$ = newNode('binary',{ op: '>', left: $1, right: $3 }); }
    | relacional LE aditiva { $$ = newNode('binary',{ op: '<=', left: $1, right: $3 }); }
    | relacional GE aditiva { $$ = newNode('binary',{ op: '>=', left: $1, right: $3 }); }
    ;

aditiva
    : multiplicativa { $$ = $1; }
    | aditiva '+' multiplicativa { $$ = newNode('binary',{ op: '+', left: $1, right: $3 }); }
    | aditiva '-' multiplicativa { $$ = newNode('binary',{ op: '-', left: $1, right: $3 }); }
    ;

multiplicativa
    : cast { $$ = $1; }
    | multiplicativa '*' cast { $$ = newNode('binary',{ op: '*', left: $1, right: $3 }); }
    | multiplicativa '/' cast { $$ = newNode('binary',{ op: '/', left: $1, right: $3 }); }
    | multiplicativa '%' cast { $$ = newNode('binary',{ op: '%', left: $1, right: $3 }); }
    ;

posfixa_completo
    : primaria
    | posfixa_completo '[' expressao ']'
    | posfixa_completo '(' argumentos ')'
    | posfixa_completo '.' ID
    | posfixa_completo ARROW ID
    | posfixa_completo INC
    | posfixa_completo DEC
    ;

unario
    : posfixa_completo %prec LOW_PRIORITY_REDUCE
    | INC unario
    | DEC unario
    | '&' cast
    | '*' cast
    | '+' cast
    | '-' cast
    | '!' cast
    | SIZEOF '(' especificadores_tipo ')'
    | SIZEOF unario
    ;

cast
    : '(' especificadores_tipo ponteiro ')' cast
    | '(' especificadores_tipo ')' cast
    | unario
    ;

primaria
    : ID { $$ = newNode('id',{ name: $1 }); }
    | INT_LIT { $$ = newNode('int',{ value: parseInt($1,10) }); }
    | FLOAT_LIT { $$ = newNode('float',{ value: parseFloat($1) }); }
    | STRING_LIT { $$ = newNode('string',{ value: $1 }); }
    | CHAR_LIT { $$ = newNode('char',{ value: $1 }); }
    | '(' expressao ')' { $$ = $2; }
    ;

argumentos
    : lista_argumentos
    | /* vazio */
    ;

lista_argumentos
    : expressao
    | lista_argumentos ',' expressao
    ;