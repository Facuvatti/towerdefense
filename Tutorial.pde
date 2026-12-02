// Tutorial guiado por acciones reales del jugador. Se integra con el bucle principal.
boolean tutorialActivo = false;
int tutorialPaso = 0;
PVector tutorialPosInicio = new PVector();
int tutorialTorresIniciales = 0, tutorialBarrerasIniciales = 0;
boolean tutorialTiendaAbierta = false;
boolean tutorialBarreraConstruida = false;
boolean tutorialAtaqueRealizado = false;

String[] tutorialTitulos = {
  "MOVETE POR EL MAPA",
  "ENTRA A LA TORRE",
  "LA TIENDA SOLO FUNCIONA DESDE ADENTRO",
  "SALÍ DE LA TORRE",
  "CONSTRUI TUS TORRETAS",
  "LEVANTA BARRERAS",
  "COMBATE Y ARMAMENTO",
  "OLEADAS Y TIPOS DE ZOMBIES"
};

String[] tutorialTextos = {
  "Usá WASD o las flechas configuradas para moverte. El cursor apunta tu arma. Alejate al menos 120 píxeles del punto inicial para conocer el terreno.",
  "Acercate a la torre central y usá la tecla de interacción configurada. Dentro de la torre quedás protegido y no podés caminar.",
  "La tienda se abre con la tecla configurada para tienda y ÚNICAMENTE mientras estás dentro de la torre. Afuera no funciona. Comprá armas, munición, curación, reparación, madera y mejoras con monedas/materiales. Abrila y cerrala para continuar.",
  "Volvé a presionar la tecla de torre para bajar. La tienda deja de estar disponible al salir. Vas a necesitar moverte por el mapa para construir y combatir.",
  "Hacé CLICK DERECHO en una posición válida para comprar una torreta ($100). Separalas al menos 90 px y no las pongas pegadas a la torre ni a una barrera. Presioná " + teclaTutorial("alcance") + " para ver las zonas semitransparentes donde no podés construir: alrededor de cada torreta y de cada barrera. Volvé a presionarla para ocultarlas.",
  "Presioná la tecla configurada para barreras y mantené CLICK IZQUIERDO mientras arrastrás. Cada bloque cuesta 8 de madera; empezás con 300. En la tienda podés comprar 150 más por $40. Volvé a presionar esa tecla para salir del modo.",
  "Con CLICK IZQUIERDO atacás. Las armas de fuego consumen munición; las cuerpo a cuerpo tienen distintos alcances y formas de impacto. Usá 1-9 para cambiar entre armas compradas, ESPACIO para saltar barreras y T para previsualizar el alcance de torretas.",
  "Las oleadas aumentan la presión. Caminantes son básicos; corredores rápidos; tanques resistentes; jefes muy fuertes. También hay saltadores, voladores, demoledores, berserkers, regeneradores y sanadores. Priorizá amenazas y protegé la torre."
};

void iniciarTutorialPartida() {
  nuevaPartida();
  tutorialActivo = true;
  tutorialPaso = 0;
  tutorialPosInicio.set(jugador.pos);
  tutorialTorresIniciales = torres.size();
  tutorialBarrerasIniciales = barreras.size();
  tutorialTiendaAbierta = false;
  tutorialBarreraConstruida = false;
  tutorialAtaqueRealizado = false;
  cuentaAtras = Integer.MAX_VALUE;
}

void actualizarTutorial() {
  if (!tutorialActivo) return;
  if (tutorialPaso == 0 &&
      PVector.dist(jugador.pos, tutorialPosInicio) >= 120) {
    tutorialPaso = 1;
  } else if (tutorialPaso == 1 && jugador.enTorre) {
    tutorialPaso = 2;
  } else if (tutorialPaso == 2) {
    if (estado == TIENDA) tutorialTiendaAbierta = true;
    else if (tutorialTiendaAbierta && estado == JUEGO) tutorialPaso = 3;
  } else if (tutorialPaso == 3 && !jugador.enTorre) {
    tutorialTorresIniciales = torres.size();
    tutorialPaso = 4;
  } else if (tutorialPaso == 4 && torres.size() > tutorialTorresIniciales) {
    tutorialBarrerasIniciales = barreras.size();
    tutorialPaso = 5;
  } else if (tutorialPaso == 5) {
    if (barreras.size() > tutorialBarrerasIniciales) tutorialBarreraConstruida = true;
    if (tutorialBarreraConstruida && !modoBarrera) tutorialPaso = 6;
  } else if (tutorialPaso == 6 && tutorialAtaqueRealizado) {
    tutorialPaso = 7;
  }
}

void finalizarTutorial() {
  tutorialActivo = false;
  if (estado == TIENDA) estado = JUEGO;
  if (estado == PAUSA) estado = JUEGO;
  cuentaAtras = 180;
  baseDatos.guardarPartida(false);
}

String teclaTutorial(String accion) {
  char k = jugador.controles.get(accion);
  return k == ' ' ? "ESPACIO" : str(Character.toUpperCase(k));
}

void dibujarTutorial() {
  if (!tutorialActivo || estado == FIN || estado == MENU) return;
  float pw = min(900, width - 40);
  float ph = 174;
  float px = (width - pw) / 2;
  float py = 88;

  rectMode(CORNER);
  noStroke();
  fill(8, 14, 18, 238);
  rect(px, py, pw, ph, 12);
  fill(70, 190, 135);
  rect(px, py, pw, 4, 2);
  fill(255, 220, 110);
  textAlign(LEFT, CENTER);
  textSize(20);
  text(tutorialTitulos[tutorialPaso], px + 24, py + 30);
  fill(175, 205, 190);
  textAlign(RIGHT, CENTER);
  textSize(13);
  text("ETAPA " + (tutorialPaso + 1) + " / " + tutorialTitulos.length, px + pw - 24, py + 30);

  fill(238);
  textAlign(LEFT, TOP);
  textSize(15);
  String contenido = tutorialTextos[tutorialPaso];
  if (tutorialPaso == 1)
    contenido = "Acercate a la torre central y presioná " + teclaTutorial("torre") +
      ". Dentro de la torre quedás protegido y no podés caminar.";
  else if (tutorialPaso == 2)
    contenido = "La tienda se abre con " + teclaTutorial("tienda") +
      " y ÚNICAMENTE mientras estás dentro de la torre. Afuera no funciona y si la torre cae, perdés el acceso. Comprá armas, munición, curación, reparación y madera con monedas; los materiales sirven para mejorar la torre. Abrila y cerrala para continuar.";
  else if (tutorialPaso == 4)
    contenido = "Hacé CLICK DERECHO en una posición válida para comprar una torreta ($100). Separalas al menos 90 px y no las pongas pegadas a la torre ni a una barrera. Presioná " +
      teclaTutorial("alcance") + " para mostrar las zonas semitransparentes que bloquean la construcción alrededor de torretas y barreras; volvé a presionarla para ocultarlas.";
  else if (tutorialPaso == 5)
    contenido = "Presioná " + teclaTutorial("barrera") +
      " para activar construcción y mantené CLICK IZQUIERDO mientras arrastrás. Cada bloque cuesta 8 de madera; empezás con 300. En la tienda podés comprar 150 más por $40. Volvé a presionar " +
      teclaTutorial("barrera") + " para salir del modo.";
  else if (tutorialPaso == 6)
    contenido = "Con CLICK IZQUIERDO atacás. Las armas de fuego consumen munición; las cuerpo a cuerpo tienen distintos alcances y formas de impacto. Usá 1-9 para cambiar entre armas compradas, " +
      teclaTutorial("saltar") + " para saltar barreras y " + teclaTutorial("alcance") +
      " para previsualizar el alcance de torretas.";
  text(contenido, px + 24, py + 57, pw - 48, 72);

  fill(170, 190, 180);
  textAlign(LEFT, CENTER);
  textSize(12);
  text("ESC: omitir tutorial", px + 24, py + 151);
  if (tutorialPaso == 7) {
    boolean hover = mouseX > px + pw - 220 && mouseX < px + pw - 24 &&
      mouseY > py + 126 && mouseY < py + 162;
    fill(hover ? color(90, 190, 110) : color(50, 125, 75));
    rect(px + pw - 220, py + 126, 196, 36, 7);
    fill(255);
    textAlign(CENTER, CENTER);
    textSize(14);
    text("COMENZAR OLEADAS", px + pw - 122, py + 144);
  } else {
    fill(255, 220, 130);
    textAlign(RIGHT, CENTER);
    text("Completá la acción para avanzar", px + pw - 24, py + 151);
  }
  rectMode(CENTER);
}
