// TOWER DEFENSE ZOMBIES - Facundo Vattino & Santiago Villarroel
// Main: estados, bucle, colisiones globales, HUD y menu.
final int MENU = 0, JUEGO = 1, PAUSA = 2, FIN = 3, TIENDA = 4, IDENTIDAD = 5, SELECCION = 6, EDITOR = 7, RANKING_PERSONAL = 8, RANKING_GENERAL = 9;
int CENTRO_Y;   // centro vertical del mapa, calculado segun la resolucion
// Zoom unico de renderizado: el mundo y la interfaz comparten este factor.
final float ESCALA_GLOBAL = 1.20;

// Convierte las coordenadas fisicas del cursor al espacio logico previo al zoom.
float mouseLogicoX() {
  return width / 2.0 + (mouseX - width / 2.0) / ESCALA_GLOBAL;
}
float mouseLogicoY() {
  return height / 2.0 + (mouseY - height / 2.0) / ESCALA_GLOBAL;
}
int estado = MENU;
Jugador jugador;
ArrayList<Zombie> zombies = new ArrayList<Zombie>();
ArrayList<Bala> balas = new ArrayList<Bala>();
ArrayList<Torre> torres = new ArrayList<Torre>();
ArrayList<Drop> drops = new ArrayList<Drop>();
ArrayList<OrbeVioleta> orbes = new ArrayList<OrbeVioleta>();
ArrayList<Barrera> barreras = new ArrayList<Barrera>();
boolean modoBarrera = false, oleadaConJefe = false;
final char TECLA_RECONSTRUIR_TORRE = 'e';
final int TIEMPO_RECONSTRUIR_TORRE_MS = 500;
int inicioReconstruccionTorre = -1, nivelTorreGuardado = 1;
String avisoReconstruccion = "";
int avisoReconstruccionT = 0;
final float MADERA_MAXIMA = 600;
final float MADERA_INICIAL = 300;
final float CANTIDAD_COMPRA_MADERA = 150;
float madera = MADERA_INICIAL;
TorreCentral torre;   // null cuando fue destruida
Tienda tienda;
SistemaParticulas particulas = new SistemaParticulas();
HashMap<Character, Boolean> teclas = new HashMap<Character, Boolean>();
PGraphics fondo, grillaBarrera;
boolean mostrarAlcanceTorreta = false;
int vistaTorreT = 0;
float vistaTorreX = 0, vistaTorreY = 0;
boolean vistaTorreValida = false;
String motivoVistaTorre = "";
int oleada = 0, monedas = 0, materiales = 0, puntaje = 0, cuentaAtras = 0, bannerT = 0, avisoT = 0, remapIdx = -1;
float shake = 0;
int gastoT = 0, gastoMonto = 0, dineroFlashT = 0;
float gastoX = 0, gastoY = 0;
String[] acciones = {"arriba", "abajo", "izquierda", "derecha", "torre", "tienda", "barrera", "saltar", "alcance"};
BaseDatos baseDatos = new BaseDatos();
String entradaJugador = "";
ArrayList<JSONObject> partidasDisponibles = new ArrayList<JSONObject>();
int partidaSeleccionada = 0;
ArrayList<JSONObject> rankingVisible = new ArrayList<JSONObject>();
int rankingDesplazamiento = 0;
boolean rankingPersonalPendiente = false;

void setup() {
  fullScreen();
  CENTRO_Y = height / 2;
  noSmooth();
  baseDatos.cargar();
  iniciarCampo();
  crearGrillaBarrera();
  textFont(createFont("Monospaced.bold", 16));
  crearFondo();
  crearCatalogo();
  baseDatos.cargarArmasCreadasEnCatalogo();
  torre = new TorreCentral(width/2, CENTRO_Y);
  nivelTorreGuardado = 1;
  jugador = new Jugador(width/2, CENTRO_Y + 70);
  tienda = new Tienda();
}

void nuevaPartida() {
  zombies.clear(); balas.clear(); torres.clear(); drops.clear(); orbes.clear(); barreras.clear(); particulas.lista.clear();
  modoBarrera = false; ultimaColumnaBarrera = -1; ultimaFilaBarrera = -1; inicioReconstruccionTorre = -1; nivelTorreGuardado = 1; madera = MADERA_INICIAL; oleadaConJefe = false;
  gastoT = 0; dineroFlashT = 0;
  iniciarCampo();
  crearFondo();
  torre = new TorreCentral(width/2, CENTRO_Y);
  jugador.reiniciar(width/2, CENTRO_Y + 70);
  oleada = 0; puntaje = 0; monedas = 150; materiales = 0; cuentaAtras = 200; bannerT = 0; avisoT = 0;
  estado = JUEGO;
  baseDatos.crearNuevaPartida();
}

void draw() {
  background(0);

  // Un solo zoom para escenas, entidades, menus y ventanas modales.
  pushMatrix();
  translate(width / 2.0, height / 2.0);
  scale(ESCALA_GLOBAL);
  translate(-width / 2.0, -height / 2.0);
  dibujarFrameEscalado();
  popMatrix();

  // El HUD se dibuja despues para agrandarse desde los bordes sin quedar recortado.
  if (estado == JUEGO || estado == PAUSA || estado == TIENDA || estado == FIN)
    dibujarHUD();

  // Las ventanas modales conservan su orden: siempre se dibujan sobre el HUD.
  if (estado == PAUSA || estado == TIENDA || estado == FIN) {
    pushMatrix();
    translate(width / 2.0, height / 2.0);
    scale(ESCALA_GLOBAL);
    translate(-width / 2.0, -height / 2.0);
    if (estado == PAUSA) overlay("PAUSA", "P para continuar");
    if (estado == TIENDA) tienda.mostrar();
    if (estado == FIN) overlay("GAME OVER", "Oleada " + oleada + "   Puntaje " + puntaje + "\nENTER para reiniciar");
    popMatrix();
  }
}

void dibujarFrameEscalado() {
  if (estado == MENU) { dibujarMenu(); return; }
  if (estado == RANKING_PERSONAL) { dibujarRanking(false); return; }
  if (estado == RANKING_GENERAL) { dibujarRanking(true); return; }
  if (estado == IDENTIDAD) { dibujarIdentidad(); return; }
  if (estado == SELECCION) { dibujarSelectorPartidas(); return; }
  if (estado == EDITOR) { dibujarEditor(); return; }
  if (estado == JUEGO) actualizarJuego();
  dibujarJuego();
}

void actualizarJuego() {
  jugador.actualizar();
  if (modoBarrera) construirBarrera();   // en modo construccion el click dibuja en vez de disparar
  else if (mousePressed && mouseButton == LEFT) jugador.atacar();
  for (Barrera b : barreras) b.actualizar();   // descuenta el flash de golpe
  for (OrbeVioleta orbe : orbes) orbe.actualizar();
  for (Zombie z : zombies) z.actualizar();
  resolverSeparacionZombies();
  for (int i = orbes.size()-1; i >= 0; i--) {
    OrbeVioleta orbe = orbes.get(i);
    boolean recogido = false;
    for (Zombie z : zombies) {
      if (!z.potenciado && orbe.colision(z)) {
        z.potenciar();
        particulas.emitir(z.pos, 18, color(190, 90, 255), 1, 3.5, 3, 32, 0, TWO_PI);
        recogido = true;
        break;
      }
    }
    if (recogido || orbe.murio()) orbes.remove(i);
  }
  for (Bala b : balas) b.actualizar();
  for (Torre t : torres) t.actualizar();
  if (torre != null) torre.actualizar();
  for (Drop d : drops) d.actualizar();

  // Impactos bala -> zombie
  for (Bala b : balas)
    for (Zombie z : zombies)
      if (b.vida > 0 && !b.golpeados.contains(z) && b.colision(z)) {
        z.herir(b.dano); particulas.sangre(b.pos, 5);
        if (b.perfora > 0) { b.perfora--; b.golpeados.add(z); }   // atraviesa y sigue
        else { b.vida = 0; break; }
      }

  // Limpieza de listas (recorrido inverso: sin fugas ni saltos)
  for (int i = zombies.size()-1; i >= 0; i--) {
    Zombie z = zombies.get(i);
    if (z.murio()) { puntaje += z.puntos; soltarDrops(z); particulas.sangre(z.pos, 24); mancha(z.pos); zombies.remove(i); }
  }
  for (int i = balas.size()-1; i >= 0; i--) if (balas.get(i).murio()) balas.remove(i);
  for (int i = barreras.size()-1; i >= 0; i--) {
    Barrera b = barreras.get(i);
    if (b.murio()) {
      for (PVector p : b.puntos) astillas(p);
      quitarBarrera(b);
      barreras.remove(i);
    }
  }
  for (int i = drops.size()-1; i >= 0; i--) {   // recoleccion al pasar por arriba
    Drop d = drops.get(i);
    if (d.alcanzable() && d.colision(jugador)) { recoger(d); drops.remove(i); }
    else if (d.murio()) drops.remove(i);
  }
  for (int i = torres.size()-1; i >= 0; i--) {
    if (torres.get(i).murio()) { particulas.explosion(torres.get(i).pos); shake = 8; torres.remove(i); }
  }
  if (torre != null && torre.murio()) {   // conserva el nivel para reconstruir la torre
    nivelTorreGuardado = torre.nivel;
    if (jugador.enTorre) jugador.bajar();
    particulas.explosion(torre.pos); particulas.explosion(torre.pos);
    escombros(torre.pos); shake = 14; avisoT = 180;
    torre = null; inicioReconstruccionTorre = -1;
  }
  actualizarReconstruccionTorre();
  particulas.actualizar();
  if (jugador.murio() && estado != FIN) { estado = FIN; particulas.explosion(jugador.pos); shake = 12; baseDatos.guardarPartida(true); }
  if (estado == JUEGO && frameCount % 120 == 0) baseDatos.guardarPartida(false);

  // Flujo de oleadas
  if (zombies.isEmpty()) {
    if (cuentaAtras <= 0 && oleada >= 0) {
      if (oleada > 0) {
        monedas += 20*oleada; jugador.vida = min(jugador.vidaMax, jugador.vida + 25);
        jugador.municion = min(jugador.municionMax, jugador.municion + 20);   // para no quedar trabado sin balas
      }
      cuentaAtras = 600;
    } else if (--cuentaAtras <= 0) { iniciar_oleada(); }
  }
  if (bannerT > 0) bannerT--;
  if (avisoT > 0) avisoT--;
}

void actualizarReconstruccionTorre() {
  if (torre != null || estado != JUEGO) { inicioReconstruccionTorre = -1; return; }
  Boolean mantener = teclas.get(TECLA_RECONSTRUIR_TORRE);
  if (mantener == null || !mantener) { inicioReconstruccionTorre = -1; return; }
  if (!contornoTorreCompleto()) { inicioReconstruccionTorre = -1; avisoReconstruccion = "Completa el contorno de barreras"; avisoReconstruccionT = 2; return; }
  int costo = materialesMejoraTorre();
  if (materiales < costo) { inicioReconstruccionTorre = -1; avisoReconstruccion = "Faltan materiales para reconstruir"; avisoReconstruccionT = 2; return; }
  if (inicioReconstruccionTorre < 0) inicioReconstruccionTorre = millis();
  if (millis() - inicioReconstruccionTorre < TIEMPO_RECONSTRUIR_TORRE_MS) return;
  materiales -= costo;
  torre = new TorreCentral(width/2, CENTRO_Y);
  torre.nivel = nivelTorreGuardado;
  torre.iniciarAnimacionConstruccion();
  torre.vidaMax = 600 + (torre.nivel - 1) * 200; torre.vida = torre.vidaMax;
  inicioReconstruccionTorre = -1;
  avisoReconstruccion = "Torre reconstruida"; avisoReconstruccionT = 90;
  particulas.emitir(torre.pos, 35, color(190, 200, 210), 1, 4, 5, 45, 0, PI);
  particulas.emitir(torre.pos, 42, color(255, 215, 105), 1.2, 5.2, 4, 42, 0, TWO_PI);
  particulas.emitir(torre.pos, 22, color(255, 250, 215), 0.8, 3.8, 3, 34, 0, TWO_PI);
}

void mancha(PVector p) {
  fondo.beginDraw(); fondo.noStroke(); fondo.fill(100, 10, 20, 110);
  fondo.rect(p.x - 6, p.y - 4, random(6, 14), random(5, 10)); fondo.endDraw();
}

void escombros(PVector p) {
  fondo.beginDraw(); fondo.noStroke();
  for (int i = 0; i < 26; i++) {
    fondo.fill(random(50, 110), random(46, 100), random(40, 90));
    fondo.rect(p.x + random(-40, 40), p.y + random(-40, 40), random(4, 12), random(4, 10));
  }
  fondo.endDraw();
}

void dibujarJuego() {
  rectMode(CENTER);
  pushMatrix();
  translate(random(-shake, shake), random(-shake, shake)); shake *= 0.85;
  image(fondo, 0, 0);
  if (estado == JUEGO && modoBarrera) dibujarGrillaBarrera();
  if (torre == null) dibujarContornoGuiaTorre();
  for (Drop d : drops) d.mostrar();
  for (OrbeVioleta orbe : orbes) orbe.mostrar();
  for (Barrera b : barreras) b.mostrar();
  if (torre != null) torre.mostrar();
  for (Torre t : torres) t.mostrar();
  for (Zombie z : zombies) z.mostrar();
  for (Bala b : balas) b.mostrar();
  if (estado != FIN) jugador.mostrar();
  particulas.mostrar();
  if (estado == JUEGO) {
    if (modoBarrera) previsualizarBarrera();
    else if (mostrarAlcanceTorreta || vistaTorreT > 0) previsualizarTorre();
    indicadorTorre();
  }
  popMatrix();
}

void mostrarAnimacionTorreta(float x, float y, String error) {
  vistaTorreX = x; vistaTorreY = y;
  vistaTorreValida = error == null;
  motivoVistaTorre = error == null ? "" : error;
  vistaTorreT = 24;
}

void previsualizarTorre() {
  boolean animando = vistaTorreT > 0;
  boolean seguirCursor = mostrarAlcanceTorreta;
  if (!animando && !seguirCursor) return;

  float x = seguirCursor ? mouseLogicoX() : vistaTorreX;
  float y = seguirCursor ? mouseLogicoY() : vistaTorreY;
  String err = animando && !seguirCursor ? motivoVistaTorre : motivoTorreta(x, y);
  boolean ok = animando && !seguirCursor ? vistaTorreValida : err == null;

  float progreso = animando ? 1 - vistaTorreT / 24.0 : 1;
  float escala = animando ? 0.72 + 0.28 * sin(progreso * HALF_PI) : 1;
  int alfa = animando ? round(210 * vistaTorreT / 24.0) : 135;

  noFill(); stroke(255, 80, 80, 40);
  for (Torre t : torres) ellipse(t.pos.x, t.pos.y, 2 * DIST_TORRETAS, 2 * DIST_TORRETAS);
  stroke(ok ? color(120, 255, 140, alfa) : color(255, 80, 80, alfa));
  strokeWeight(2);
  ellipse(x, y, 2 * ALCANCE_TORRETA * escala, 2 * ALCANCE_TORRETA * escala);
  noStroke();
  fill(ok ? color(120, 255, 140, alfa) : color(255, 80, 80, alfa));
  rect(x, y, 30 * escala, 30 * escala);

  // Precio y saldo visibles tanto al previsualizar como al intentar una colocación inválida.
  float etiquetaX = constrain(x, 112, width - 112);
  float etiquetaY = constrain(y + 42, 70, height - 138);
  rectMode(CENTER); noStroke(); fill(0, 210);
  rect(etiquetaX, etiquetaY, 214, 27, 6);
  texto("TORRETA  $" + COSTO_TORRE + "   |   SALDO $" + monedas,
        etiquetaX, etiquetaY, 12, ok ? color(170, 255, 180) : color(255, 150, 140), CENTER);
  if (!ok && err.length() > 0)
    texto(err, x, y - 28, 12, color(255, 150, 130, alfa), CENTER);

  if (animando) vistaTorreT--;
}

void indicadorTorre() {
  if (jugador.arma instanceof ArmaDeFuego && jugador.sinBalasT > 0)
    texto("SIN BALAS", jugador.pos.x, jugador.pos.y - 32, 12, color(255, 90, 80), CENTER);
  if (torre == null) {
    int requerido = materialesMejoraTorre();
    color c = materiales >= requerido ? color(120, 255, 145) : color(220);
    texto("MAT " + materiales + "/" + requerido, width/2, CENTRO_Y + 82, 14, c, CENTER);
    String instruccion = "MANTENE E 0,5 s: reconstruir torre";
    if (avisoReconstruccionT > 0 && avisoReconstruccion.length() > 0) instruccion = avisoReconstruccion;
    texto(instruccion, width/2, CENTRO_Y + 101, 12, avisoReconstruccionT > 0 ? color(255, 210, 120) : color(235), CENTER);
    if (avisoReconstruccionT > 0) avisoReconstruccionT--;
    return;
  }
  String tecla = str(Character.toUpperCase(jugador.controles.get("torre")));
  if (jugador.enTorre)
    texto(tecla + ": bajar   " + Character.toUpperCase(jugador.controles.get("tienda")) + ": tienda",
          jugador.pos.x, jugador.pos.y + torre.radio + 16, 12, color(255, 230), CENTER);
  else if (jugador.cercaDeTorre())
    texto(tecla + ": subir", torre.pos.x, torre.pos.y + torre.radio + 18, 12,
          jugador.puedeCambiarTorre() ? color(255, 230) : color(160, 160), CENTER);
}

void dibujarHUD() {
  // Barra superior: crece desde el borde superior y mantiene el centro horizontal.
  pushMatrix();
  translate(width / 2.0, 0);
  scale(ESCALA_GLOBAL);
  translate(-width / 2.0, 0);
  rectMode(CORNER); noStroke(); fill(0, 150); rect(0, 0, width, 46);
  // Indicadores agrupados y centrados.
  float[] anchos = {150, 150, 105, 115, 85, 95, 150};
  float separacion = 12, total = 0;
  for (float a : anchos) total += a;
  total += separacion * (anchos.length - 1);
  float x = max(8, (width - total) / 2);
  barra(x, 15, 140, 16, jugador.vida / (float) jugador.vidaMax, color(210, 50, 60));
  texto("HP " + max(0, jugador.vida), x + 70, 23, 12, color(255), CENTER);
  x += anchos[0] + separacion;
  if (torre != null) {
    barra(x, 15, 140, 16, torre.vida / (float) torre.vidaMax, color(150, 150, 165));
    texto("TORRE " + max(0, torre.vida), x + 70, 23, 12, color(255), CENTER);
  } else texto("TORRE CAIDA", x + 70, 23, 12, color(230, 70, 60), CENTER);
  x += anchos[1] + separacion;
  texto("OLEADA " + oleada, x, 23, 16, color(255, 220, 80), LEFT);
  x += anchos[2] + separacion;
  if (jugador.arma instanceof ArmaDeFuego) {
    boolean pocas = jugador.municion < 15;
    if (!(jugador.municion == 0 && (frameCount / 15) % 2 == 0))
      texto("BALAS " + jugador.municion, x, 23, 15,
        pocas ? color(255, 110, 100) : color(245, 220, 150), LEFT);
  } else {
    texto("MELEE", x, 23, 15, color(215, 195, 155), LEFT);
  }
  x += anchos[3] + separacion;
  texto("$ " + monedas, x, 23, 15,
        dineroFlashT > 0 ? color(255, 255, 150) : color(130, 220, 145), LEFT);
  x += anchos[4] + separacion;
  texto("MAT " + materiales, x, 23, 15, color(190, 220, 245), LEFT);
  x += anchos[5] + separacion;
  texto("PUNTOS " + puntaje, x, 23, 15, color(245), LEFT);

  if (avisoT > 0) texto("LA TORRE CAYO", width/2, height*0.42, 40, color(230, 70, 60, min(255, avisoT*4)), CENTER);
  if (bannerT > 0) {
    texto("OLEADA " + oleada, width/2, height*0.3, 56, color(255, 220, 80, min(255, bannerT*4)), CENTER);
    if (oleadaConJefe) texto("JEFE A LA VISTA", width/2, height*0.3 + 50, 24, color(230, 70, 90, min(255, bannerT*4)), CENTER);
  } else if (estado == JUEGO && zombies.isEmpty() && oleada > 0) {
    texto("Siguiente oleada en " + ceil(cuentaAtras/60.0) + "  (+$" + 20*oleada + "  +20 balas)",
          width/2, height*0.3, 22, color(255), CENTER);
  }

  popMatrix();

  // Panel inferior: mismo factor, anclado al borde inferior.
  if (estado == JUEGO || estado == PAUSA) {
    pushMatrix();
    translate(width / 2.0, height);
    scale(ESCALA_GLOBAL);
    translate(-width / 2.0, -height);
    dibujarPanelControles();
    popMatrix();
  }

  // El aviso del gasto pertenece al mundo, no a la barra superior.
  pushMatrix();
  translate(width / 2.0, height / 2.0);
  scale(ESCALA_GLOBAL);
  translate(-width / 2.0, -height / 2.0);
  if (gastoT > 0) {
    float avance = 1 - gastoT / 48.0;
    int alfa = round(255 * gastoT / 48.0);
    texto("-$" + gastoMonto, gastoX, gastoY - 18 - avance * 28, 14,
          color(255, 238, 150, alfa), CENTER);
    gastoT--;
  }
  popMatrix();

  if (dineroFlashT > 0) dineroFlashT--;
  rectMode(CENTER);
}

void dibujarPanelControles() {
  float alto = 116;
  float ancho = min((width - 24) / ESCALA_GLOBAL, 1360);
  float centroY = height - alto/2 - 8;
  float tam = constrain(width / 92.0, 12, 16);
  rectMode(CENTER);
  stroke(120, 150, 115, 180); strokeWeight(1);
  fill(5, 14, 10, 218);
  rect(width/2, centroY, ancho, alto, 12);
  noStroke();
  texto("CONTROLES", width/2, centroY - 44, round(tam + 1), color(180, 235, 165), CENTER);

  String movimiento = "" + Character.toUpperCase(jugador.controles.get("arriba"))
    + Character.toUpperCase(jugador.controles.get("izquierda"))
    + Character.toUpperCase(jugador.controles.get("abajo"))
    + Character.toUpperCase(jugador.controles.get("derecha"));
  String linea1 = movimiento + ": mover   |   "
    + Character.toUpperCase(jugador.controles.get("torre")) + ": subir / bajar de la torre   |   "
    + Character.toUpperCase(jugador.controles.get("tienda")) + ": tienda   |   P: pausa";
  texto(linea1, width/2, centroY - 20, round(tam), color(245), CENTER);

  char teclaSaltoChar = jugador.controles.get("saltar");
  String teclaSalto = teclaSaltoChar == ' ' ? "ESPACIO" : str(Character.toUpperCase(teclaSaltoChar));
  String teclaAlcance = str(Character.toUpperCase(jugador.controles.get("alcance")));
  String estadoAlcance = mostrarAlcanceTorreta ? "ON" : "OFF";
  String linea2 = teclaSalto + ": saltar barreras   |   " + teclaAlcance
    + ": vista de torreta siempre (" + estadoAlcance + ")";
  texto(linea2, width/2, centroY + 2, round(tam), color(190, 235, 255), CENTER);

  String teclaBarrera = str(Character.toUpperCase(jugador.controles.get("barrera")));
  String linea3 = modoBarrera
    ? "CLICK IZQ. / ARRASTRA: colocar bloque   |   COSTO: " + round(COSTO_BARRERA_MADERA) + " madera   |   " + teclaBarrera + ": salir del modo barrera"
    : "CLICK IZQ.: atacar   |   CLICK DER.: construir torreta ($" + COSTO_TORRE + ")   |   " + teclaBarrera + ": modo barrera";
  texto(linea3, width/2, centroY + 24, round(tam), color(255, 225, 165), CENTER);

  String estadoArma = "ARMA: " + jugador.arma.nombre
    + (jugador.armas.size() > 1 ? "  [1-" + jugador.armas.size() + "]" : "")
    + "     MADERA: " + round(madera) + "/" + round(MADERA_MAXIMA);
  if (modoBarrera) estadoArma += "     GRILLA " + CELDA + "x" + CELDA;
  texto(estadoArma, width/2, centroY + 47, max(11, round(tam - 1)), color(205, 215, 205), CENTER);
}

void registrarGasto(int monto, float x, float y) {
  if (monto <= 0) return;
  gastoMonto = monto; gastoX = x; gastoY = y;
  gastoT = 48; dineroFlashT = 28;
}
void dibujarMenu() {
  rectMode(CORNER); image(fondo,0,0); noStroke(); fill(0,175); rect(0,0,width,height);
  float p=sin(frameCount*0.06)*5;
  float tituloY=height*0.16, zombieY=height*0.27, autoresY=height*0.34;
  float jugarY=height*0.47, editorY=height*0.58, rankingY=height*0.69;
  float rankingW=min(250, (width-64)/2.0);
  float personalX=width/2-rankingW/2-9, generalX=width/2+rankingW/2+9;
  texto("TOWER DEFENSE",width/2,tituloY+p,58,color(120,220,90),CENTER);
  texto("ZOMBIES",width/2,zombieY-p,74,color(220,60,60),CENTER);
  texto("Facundo Vattino & Santiago Villarroel",width/2,autoresY,14,color(190),CENTER);

  boolean hJ=abs(mouseLogicoX()-width/2)<130 && abs(mouseLogicoY()-jugarY)<25;
  rectMode(CENTER); fill(hJ?color(90,190,80):color(50,120,55)); stroke(20); strokeWeight(3);
  rect(width/2,jugarY,260,50); noStroke(); texto("JUGAR",width/2,jugarY,24,color(255),CENTER);

  boolean hE=abs(mouseLogicoX()-width/2)<145 && abs(mouseLogicoY()-editorY)<23;
  fill(hE?color(190,130,55):color(115,85,42)); stroke(20);
  rect(width/2,editorY,290,44); noStroke();
  texto("CREAR ARMAS / ZOMBIS",width/2,editorY,16,color(255),CENTER);

  boolean hP=abs(mouseLogicoX()-personalX)<rankingW/2 && abs(mouseLogicoY()-rankingY)<22;
  fill(hP?color(80,125,85):color(45,85,55)); stroke(20);
  rect(personalX,rankingY,rankingW,42); noStroke();
  texto("RANKING PERSONAL",personalX,rankingY,14,color(255),CENTER);

  boolean hG=abs(mouseLogicoX()-generalX)<rankingW/2 && abs(mouseLogicoY()-rankingY)<22;
  fill(hG?color(80,125,85):color(45,85,55)); stroke(20);
  rect(generalX,rankingY,rankingW,42); noStroke();
  texto("RANKING GENERAL",generalX,rankingY,14,color(255),CENTER);

  String c="";
  for(String accion:acciones) {
    String tecla = accion.equals("saltar") && jugador.controles.get(accion)==' '
      ? "ESPACIO" : str(Character.toUpperCase(jugador.controles.get(accion)));
    c+=accion.toUpperCase()+": "+tecla+"   ";
  }
  texto(c,width/2,height*0.81,12,color(230),CENTER);
  texto(remapIdx>=0?"Presiona la tecla para "+acciones[remapIdx].toUpperCase():"R: reasignar controles | ENTER: jugar | E: editor",
    width/2,height*0.87,13,remapIdx>=0?color(255,220,80):color(170),CENTER);
}

void abrirRankingPersonal() {
  if (baseDatos.jugadorActual == null || baseDatos.jugadorActual.trim().length() == 0) {
    rankingPersonalPendiente = true;
    entradaJugador = "";
    estado = IDENTIDAD;
    return;
  }
  rankingPersonalPendiente = false;
  rankingVisible = baseDatos.rankingPersonal(baseDatos.jugadorActual);
  rankingDesplazamiento = 0;
  estado = RANKING_PERSONAL;
}

void abrirRankingGeneral() {
  rankingVisible = baseDatos.rankingGeneral();
  rankingDesplazamiento = 0;
  estado = RANKING_GENERAL;
}

int filasVisiblesRanking() {
  return max(1, floor((height - height*0.32 - 105) / 34.0));
}

void dibujarRanking(boolean general) {
  rectMode(CORNER); image(fondo,0,0); noStroke(); fill(0,190); rect(0,0,width,height);
  texto(general ? "RANKING GENERAL" : "RANKING PERSONAL",
    width/2,height*0.11,34,color(150,220,120),CENTER);
  if (!general)
    texto("Jugador: "+baseDatos.jugadorActual,width/2,height*0.17,17,color(220),CENTER);
  else
    texto("Mejor puntaje de cada jugador",width/2,height*0.17,17,color(220),CENTER);

  float tablaY=height*0.25, inicioY=height*0.31, altoFila=34;
  int visibles=filasVisiblesRanking();
  int primero=constrain(rankingDesplazamiento,0,max(0,rankingVisible.size()-visibles));
  rectMode(CENTER); noStroke(); fill(45,62,48);
  rect(width/2,tablaY,width*0.82,38,6);
  if (general) {
    texto("PUESTO",width*0.14,tablaY,12,color(180,235,165),CENTER);
    texto("JUGADOR",width*0.34,tablaY,12,color(180,235,165),CENTER);
    texto("PUNTAJE",width*0.57,tablaY,12,color(180,235,165),CENTER);
    texto("OLEADA",width*0.72,tablaY,12,color(180,235,165),CENTER);
    texto("FECHA",width*0.87,tablaY,12,color(180,235,165),CENTER);
  } else {
    texto("PUESTO",width*0.20,tablaY,12,color(180,235,165),CENTER);
    texto("PUNTAJE",width*0.43,tablaY,12,color(180,235,165),CENTER);
    texto("OLEADA",width*0.62,tablaY,12,color(180,235,165),CENTER);
    texto("FECHA",width*0.82,tablaY,12,color(180,235,165),CENTER);
  }

  int fin=min(rankingVisible.size(),primero+visibles);
  for (int i=primero;i<fin;i++) {
    JSONObject fila=rankingVisible.get(i);
    float y=inicioY+(i-primero)*altoFila;
    rectMode(CENTER); noStroke(); fill((i%2==0)?color(24,36,29):color(34,43,35));
    rect(width/2,y,width*0.82,30,4);
    color dato=(i==0 && primero==0)?color(255,220,100):color(245);
    if (general) {
      texto(str(i+1),width*0.14,y,13,dato,CENTER);
      texto(fila.getString("jugador","-"),width*0.34,y,13,color(245),CENTER);
      texto(str(fila.getInt("puntaje",0)),width*0.57,y,13,dato,CENTER);
      texto(str(fila.getInt("oleada",0)),width*0.72,y,13,color(245),CENTER);
      texto(fila.getString("fecha",""),width*0.87,y,11,color(195),CENTER);
    } else {
      texto(str(i+1),width*0.20,y,13,dato,CENTER);
      texto(str(fila.getInt("puntaje",0)),width*0.43,y,13,dato,CENTER);
      texto(str(fila.getInt("oleada",0)),width*0.62,y,13,color(245),CENTER);
      texto(fila.getString("fecha",""),width*0.82,y,11,color(195),CENTER);
    }
  }
  if (rankingVisible.size()==0) {
    String vacio=general ? "Todavía no hay partidas finalizadas." : "Todavía no tenés puntajes registrados.";
    texto(vacio,width/2,height*0.48,19,color(205),CENTER);
  } else {
    texto("Puestos "+(primero+1)+"-"+fin+" de "+rankingVisible.size(),
      width/2,height*0.88,12,color(175),CENTER);
  }
  texto("↑ / ↓: desplazarse   |   ESC: volver al menú",
    width/2,height*0.93,14,color(210),CENTER);
}

void dibujarIdentidad() {
  background(13,20,18);
  texto("¿QUIÉN ESTÁ JUGANDO?",width/2,height*0.30,38,color(150,220,120),CENTER);
  texto(rankingPersonalPendiente ? "Escribí tu nombre de jugador para consultar el ranking" : "Escribí tu nombre y presioná ENTER",width/2,height*0.41,19,color(220),CENTER);
  rectMode(CENTER); stroke(130,170,120); fill(30,45,35); rect(width/2,height*0.52,min(420,width*0.75),58); noStroke();
  texto(entradaJugador+"_",width/2,height*0.52,25,color(255),CENTER);
  texto(rankingPersonalPendiente ? "Usá el mismo nombre con el que jugaste tus partidas anteriores." : "Las partidas y puntajes quedan asociados a este jugador.",width/2,height*0.64,15,color(170),CENTER);
  texto("ESC: volver al menú",width/2,height*0.78,14,color(150),CENTER);
}

void dibujarSelectorPartidas() {
  background(13,20,18);
  texto("HOLA, "+baseDatos.jugadorActual.toUpperCase(),width/2,height*0.13,30,color(150,220,120),CENTER);
  texto("PARTIDAS GUARDADAS",width/2,height*0.21,22,color(235),CENTER);
  if(partidasDisponibles.size()==0) texto("No tenés partidas pendientes.",width/2,240,19,color(190),CENTER);
  else {
    int primero=max(0,min(partidaSeleccionada-3,partidasDisponibles.size()-6));
    int ultimo=min(partidasDisponibles.size(),primero+6);
    for(int i=primero;i<ultimo;i++) {
      JSONObject p=partidasDisponibles.get(i); float y=height*0.32+(i-primero)*min(50,height*0.075);
      fill(i==partidaSeleccionada?color(70,110,65):color(35,48,40));
      rectMode(CENTER); rect(width/2,y,660,42);
      texto((i+1)+". Oleada "+p.getInt("oleada",0)+" | Puntaje "+p.getInt("puntaje",0)+
        " | $"+p.getInt("monedas",0)+" | "+p.getString("actualizada",""),width/2,y,13,color(255),CENTER);
    }
  }
  texto("↑ / ↓ elegir | ENTER reanudar | N nueva partida | ESC menú",width/2,height*0.88,14,color(210),CENTER);
}
void overlay(String t, String s) {
  rectMode(CORNER); noStroke(); fill(0, 160); rect(0, 0, width, height);
  texto(t, width/2, height/2 - 30, 60, color(230, 70, 60), CENTER);
  texto(s, width/2, height/2 + 40, 18, color(255), CENTER);
  rectMode(CENTER);
}

void barra(float x, float y, float w, float h, float pct, color c) {
  rectMode(CORNER); noStroke();
  fill(0, 180); rect(x-2, y-2, w+4, h+4);
  fill(60); rect(x, y, w, h);
  fill(c); rect(x, y, w * constrain(pct, 0, 1), h);
  fill(255, 50); rect(x, y, w * constrain(pct, 0, 1), h*0.4);
  rectMode(CENTER);
}

void texto(String s, float x, float y, int sz, color c, int al) {
  textAlign(al, CENTER); textSize(sz);
  fill(0, 190); text(s, x+2, y+2); fill(c); text(s, x, y);
}

void crearFondo() {
  fondo = createGraphics(width, height);
  fondo.beginDraw(); fondo.noStroke(); fondo.noSmooth();
  randomSeed(7); noiseSeed(7);
  int t = 16;
  for (int y = 0; y < height; y += t) for (int x = 0; x < width; x += t) {
    color c = lerpColor(color(38, 84, 46), color(66, 122, 60), noise(x*0.02, y*0.02));
    if (random(1) < 0.15) c = lerpColor(c, color(28, 66, 38), 0.5);
    float d = dist(x, y, width/2, height/2) / (width*0.6);
    c = lerpColor(c, color(8, 16, 12), constrain(d*d*0.75, 0, 0.75));
    fondo.fill(c); fondo.rect(x, y, t, t);
    if (random(1) < 0.08) { fondo.fill(96, 156, 84); fondo.rect(x + (int) random(12), y + (int) random(12), 2, 4); }
    if (random(1) < 0.012) { fondo.fill(90, 92, 100); fondo.rect(x, y+2, 8, 6); fondo.fill(140, 142, 150); fondo.rect(x, y+2, 8, 2); }
  }
  fondo.endDraw();
  randomSeed(millis());
}

void mousePressed() {
  if(estado==MENU) {
    float jugarY=height*0.47, editorY=height*0.58, rankingY=height*0.69;
    float rankingW=min(250, (width-64)/2.0);
    float personalX=width/2-rankingW/2-9, generalX=width/2+rankingW/2+9;
    if(remapIdx<0 && abs(mouseLogicoX()-width/2)<130 && abs(mouseLogicoY()-jugarY)<25) {
      entradaJugador=baseDatos.jugadorActual; rankingPersonalPendiente=false; estado=IDENTIDAD;
    } else if(abs(mouseLogicoX()-width/2)<145 && abs(mouseLogicoY()-editorY)<23) {
      tipoCreacion="ARMA"; abrirEditor();
    } else if(remapIdx<0 && abs(mouseLogicoX()-personalX)<rankingW/2 && abs(mouseLogicoY()-rankingY)<22) {
      abrirRankingPersonal();
    } else if(remapIdx<0 && abs(mouseLogicoX()-generalX)<rankingW/2 && abs(mouseLogicoY()-rankingY)<22) {
      abrirRankingGeneral();
    }
    return;
  }
  if(estado==EDITOR) {
    if(mouseLogicoX()>=EDITOR_X && mouseLogicoX()<=EDITOR_X+EDITOR_W && mouseLogicoY()>=EDITOR_Y && mouseLogicoY()<=EDITOR_Y+EDITOR_H) {
      trazoActualEditor=new ArrayList<PVector>(); trazoActualEditor.add(new PVector(mouseLogicoX(),mouseLogicoY())); trazosEditor.add(trazoActualEditor);
    } else if(mouseLogicoX()>=38 && mouseLogicoX()<=237 && mouseLogicoY()>=205 && mouseLogicoY()<=205+27*atributosCreacion.length) {
      int idx=constrain(floor((mouseLogicoY()-205)/27),0,atributosCreacion.length-1);
      atributoSeleccionado=idx;
      if(mouseLogicoX()>=185) modificarAtributo(idx,mouseButton==RIGHT?-1:1);
    }
    return;
  }
  if(estado==TIENDA) { if(mouseButton==LEFT) { tienda.click(); baseDatos.guardarPartida(false); } return; }
  if(estado==JUEGO && !modoBarrera && mouseButton==RIGHT) {
    String error = motivoTorreta(mouseLogicoX(), mouseLogicoY());
    mostrarAnimacionTorreta(mouseLogicoX(), mouseLogicoY(), error);
    if(error == null) {
      monedas-=COSTO_TORRE; torres.add(new Torre(mouseLogicoX(),mouseLogicoY()));
      registrarGasto(COSTO_TORRE, mouseLogicoX(), mouseLogicoY());
    }
  }
}
void mouseDragged() {
  if(estado==EDITOR && trazoActualEditor!=null && mouseLogicoX()>=EDITOR_X && mouseLogicoX()<=EDITOR_X+EDITOR_W &&
      mouseLogicoY()>=EDITOR_Y && mouseLogicoY()<=EDITOR_Y+EDITOR_H) {
    if(dist(mouseLogicoX(),mouseLogicoY(),trazoActualEditor.get(trazoActualEditor.size()-1).x,
      trazoActualEditor.get(trazoActualEditor.size()-1).y)>2) trazoActualEditor.add(new PVector(mouseLogicoX(),mouseLogicoY()));
  }
}
void mouseReleased() { if(estado==EDITOR) trazoActualEditor=null; ultimaColumnaBarrera=-1; ultimaFilaBarrera=-1; }
void keyPressed() {
  boolean enter=(key==ENTER || key==RETURN); char k=Character.toLowerCase(key);
  if(estado==JUEGO && key==ESC){ key=0; estado=PAUSA;}
  if(estado==PAUSA && key==ESC){ key=0; estado=MENU;}
  if(estado==EDITOR) {
    if(key==CODED) {
      if(keyCode==UP) modificarAtributo(atributoSeleccionado,1);
      if(keyCode==DOWN) modificarAtributo(atributoSeleccionado,-1);
      return;
    }
    if(key==ESC) { key=0; estado=MENU; }
    if(key==TAB) { tipoCreacion=tipoCreacion.equals("ARMA")?"ZOMBIE":"ARMA"; abrirEditor(); return; }
    if(key==DELETE) { trazosEditor.clear(); trazoActualEditor=null; return; }
    if(enter) { guardarCreacionActual(); return; }
    if(key>='1' && key<='9' && key-'1'<atributosCreacion.length) { atributoSeleccionado=key-'1'; return; }
    if(key=='0' && atributosCreacion.length>=10) { atributoSeleccionado=9; return; }
    if(key==BACKSPACE) { if(nombreCreacion.length()>0) nombreCreacion=nombreCreacion.substring(0,nombreCreacion.length()-1); }
    else if(key>=32 && key<=126 && nombreCreacion.length()<24) nombreCreacion+=key;
    return;
  }
  if(estado==IDENTIDAD) {
    if(key==ESC) { key=0; rankingPersonalPendiente=false; estado=MENU; return; }
    if(key==BACKSPACE) { if(entradaJugador.length()>0) entradaJugador=entradaJugador.substring(0,entradaJugador.length()-1); }
    else if(enter) {
      if(entradaJugador.trim().length()>0) {
        baseDatos.registrarJugador(entradaJugador);
        if (rankingPersonalPendiente) {
          abrirRankingPersonal();
        } else {
          partidasDisponibles=baseDatos.partidasActivas(baseDatos.jugadorActual);
          partidaSeleccionada=0; if(partidasDisponibles.size()>0) estado=SELECCION; else nuevaPartida();
        }
      }
    } else if(key>=32 && key<=126 && entradaJugador.length()<22) entradaJugador+=key;
    return;
  }
  if(estado==SELECCION) {
    if(key==CODED) {
      if(keyCode==UP && partidasDisponibles.size()>0) partidaSeleccionada=max(0,partidaSeleccionada-1);
      if(keyCode==DOWN && partidasDisponibles.size()>0) partidaSeleccionada=min(partidasDisponibles.size()-1,partidaSeleccionada+1);
      return;
    }
    if(key==ESC) { key=0; estado=MENU; return; }
    if(k=='n') { nuevaPartida(); return; }
    if(enter && partidasDisponibles.size()>0) { baseDatos.reanudarPartida(partidasDisponibles.get(partidaSeleccionada)); return; }
    return;
  }
  if (estado==RANKING_PERSONAL || estado==RANKING_GENERAL) {
    if (key==ESC) { key=0; estado=MENU; return; }
    if (key==CODED) {
      int maximo=max(0,rankingVisible.size()-filasVisiblesRanking());
      if (keyCode==DOWN) rankingDesplazamiento=min(maximo,rankingDesplazamiento+1);
      if (keyCode==UP) rankingDesplazamiento=max(0,rankingDesplazamiento-1);
    }
    return;
  }
  if(key==CODED) return;
  if(estado==MENU) {
    if(remapIdx>=0 && !enter) {
      jugador.controles.put(acciones[remapIdx],k); remapIdx=(remapIdx+1>=acciones.length)?-1:remapIdx+1;
    } else if(k=='r') remapIdx=0;
    else if(k=='e') { tipoCreacion="ARMA"; abrirEditor(); }
    else if(enter) { entradaJugador=baseDatos.jugadorActual; estado=IDENTIDAD; }
    return;
  }
  if(k=='p' && estado==JUEGO) { estado=PAUSA; baseDatos.guardarPartida(false); }
  else if(k=='p' || enter && estado==PAUSA) estado=JUEGO;
  if(estado==FIN && enter) { estado=MENU; baseDatos.partidaActualId=""; return; }
  Boolean yaApretada=teclas.get(k); boolean nueva=yaApretada==null || !yaApretada;
  if(estado==JUEGO && torre != null && k==jugador.controles.get("torre") && nueva && !modoBarrera) jugador.alternarTorre();
  if(estado==JUEGO && k==jugador.controles.get("saltar") && nueva) jugador.saltar();
  if(estado==JUEGO && k==jugador.controles.get("alcance") && nueva)
    mostrarAlcanceTorreta = !mostrarAlcanceTorreta;
  if(k==jugador.controles.get("tienda") && nueva) {
    if(estado==JUEGO && jugador.enTorre) { estado=TIENDA; tienda.mensajeT=0; baseDatos.guardarPartida(false); }
    else if(estado==TIENDA) { estado=JUEGO; baseDatos.guardarPartida(false); }
  }
  if((estado==JUEGO || estado==TIENDA) && k>='1' && k<='9') {
    jugador.equipar(k-'1');
    if(estado==TIENDA) baseDatos.guardarPartida(false);
  }
  if(estado==JUEGO && k==jugador.controles.get("barrera") && nueva) { modoBarrera=!modoBarrera; ultimaColumnaBarrera=-1; ultimaFilaBarrera=-1; }
  teclas.put(k,true);
}
void keyReleased() { if (key != CODED) teclas.put(Character.toLowerCase(key), false); }


void exit() {
  if(baseDatos!=null && (estado==JUEGO || estado==PAUSA || estado==TIENDA)) baseDatos.guardarPartida(false);
  if(baseDatos!=null) baseDatos.cerrar();
  super.exit();
}
