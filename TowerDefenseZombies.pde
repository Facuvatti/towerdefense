// TOWER DEFENSE ZOMBIES - Facundo Vattino & Santiago Villarroel
// Main: estados, bucle, colisiones globales, HUD y menu.
final int MENU = 0, JUEGO = 1, PAUSA = 2, FIN = 3, TIENDA = 4, IDENTIDAD = 5, SELECCION = 6, EDITOR = 7, RANKING_PERSONAL = 8, RANKING_GENERAL = 9;
int CENTRO_Y;   // centro vertical del mapa, calculado segun la resolucion
int estado = MENU;
boolean tutorialPendienteIdentidad = false;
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
  textFont(createFont("SansSerif.bold", 18));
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
  if (estado == MENU) { dibujarMenu(); return; }
  if (estado == RANKING_PERSONAL) { dibujarRanking(false); return; }
  if (estado == RANKING_GENERAL) { dibujarRanking(true); return; }
  if (estado == IDENTIDAD) { dibujarIdentidad(); return; }
  if (estado == SELECCION) { dibujarSelectorPartidas(); return; }
  if (estado == EDITOR) { dibujarEditor(); return; }
  if (estado == JUEGO) actualizarJuego();
  dibujarJuego();
  if (estado == PAUSA) overlay("PAUSA", "P para continuar");
  if (estado == TIENDA) tienda.mostrar();
  if (estado == FIN) overlay("GAME OVER", "Oleada " + oleada + "   Puntaje " + puntaje + "\nENTER para reiniciar");
  if (tutorialActivo) dibujarTutorial();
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
      if (z.puedeAbsorberOrbe() && !z.potenciado && orbe.colision(z)) {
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

  // Durante el tutorial las oleadas quedan suspendidas hasta completar la guia.
  if (!tutorialActivo && zombies.isEmpty()) {
    if (cuentaAtras <= 0 && oleada >= 0) {
      if (oleada > 0) {
        monedas += 20*oleada; jugador.vida = min(jugador.vidaMax, jugador.vida + 25);
        jugador.municion = min(jugador.municionMax, jugador.municion + 20);
      }
      cuentaAtras = 600;
    } else if (--cuentaAtras <= 0) { iniciar_oleada(); }
  }
  if (tutorialActivo) actualizarTutorial();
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
    // Los indicadores de estado y controles se dibujan en las franjas del HUD.
  }
  popMatrix();
  dibujarHUD();
}

void mostrarAnimacionTorreta(float x, float y, String error) {
  vistaTorreX = x; vistaTorreY = y;
  vistaTorreValida = error == null;
  motivoVistaTorre = error == null ? "" : error;
  vistaTorreT = 24;
}

// Areas donde no se puede construir una torreta: separacion minima entre torretas
// y distancia de seguridad alrededor de cada bloque de barrera.
// Dibuja como bloques de la grilla todas las celdas que intersectan una zona
// donde la colocacion de una torreta esta prohibida.
void dibujarCeldaProhibida(int columna, int fila, color relleno, color borde) {
  if (columna < 0 || fila < 0 || columna >= cols || fila >= filas) return;
  float x = columna * CELDA;
  float y = fila * CELDA;
  noStroke();
  fill(relleno);
  rect(x, y, CELDA, CELDA);
  noFill();
  stroke(borde);
  strokeWeight(0.8);
  rect(x + 0.4, y + 0.4, CELDA - 0.8, CELDA - 0.8);
}

void dibujarZonasProhibidasTorreta() {
  pushStyle();
  rectMode(CORNER);

  // Separacion minima entre torretas: se marcan las celdas de 8x8
  // que tocan el radio de exclusion, no un circulo continuo.
  color rellenoTorreta = color(255, 85, 75, 48);
  color bordeTorreta = color(255, 115, 100, 125);
  for (Torre t : torres) {
    int minCol = max(0, floor((t.pos.x - DIST_TORRETAS) / CELDA));
    int maxCol = min(cols - 1, floor((t.pos.x + DIST_TORRETAS) / CELDA));
    int minFila = max(0, floor((t.pos.y - DIST_TORRETAS) / CELDA));
    int maxFila = min(filas - 1, floor((t.pos.y + DIST_TORRETAS) / CELDA));
    for (int fila = minFila; fila <= maxFila; fila++) {
      for (int col = minCol; col <= maxCol; col++) {
        float x0 = col * CELDA, y0 = fila * CELDA;
        float qx = constrain(t.pos.x, x0, x0 + CELDA);
        float qy = constrain(t.pos.y, y0, y0 + CELDA);
        float dx = t.pos.x - qx, dy = t.pos.y - qy;
        if (dx * dx + dy * dy < DIST_TORRETAS * DIST_TORRETAS)
          dibujarCeldaProhibida(col, fila, rellenoTorreta, bordeTorreta);
      }
    }
  }

  // Las barreras bloquean un margen de 14 + HUECO desde sus bordes.
  // Se rasteriza el margen respetando la distancia real al bloque cuadrado.
  float margenBarrera = 14 + HUECO;
  color rellenoBarrera = color(255, 175, 75, 48);
  color bordeBarrera = color(255, 190, 105, 125);
  for (Barrera b : barreras) {
    if (!b.solida()) continue;
    int minCol = max(0, floor((b.minX - margenBarrera) / CELDA));
    int maxCol = min(cols - 1, floor((b.maxX + margenBarrera) / CELDA));
    int minFila = max(0, floor((b.minY - margenBarrera) / CELDA));
    int maxFila = min(filas - 1, floor((b.maxY + margenBarrera) / CELDA));
    for (int fila = minFila; fila <= maxFila; fila++) {
      for (int col = minCol; col <= maxCol; col++) {
        float x0 = col * CELDA, y0 = fila * CELDA;
        float dx = max(max(b.minX - (x0 + CELDA), 0), x0 - b.maxX);
        float dy = max(max(b.minY - (y0 + CELDA), 0), y0 - b.maxY);
        if (dx * dx + dy * dy < margenBarrera * margenBarrera)
          dibujarCeldaProhibida(col, fila, rellenoBarrera, bordeBarrera);
      }
    }
  }
  popStyle();
}
void previsualizarTorre() {
  boolean animando = vistaTorreT > 0;
  boolean seguirCursor = mostrarAlcanceTorreta;
  if (!animando && !seguirCursor) return;

  float x = seguirCursor ? mouseX : vistaTorreX;
  float y = seguirCursor ? mouseY : vistaTorreY;
  String err = animando && !seguirCursor ? motivoVistaTorre : motivoTorreta(x, y);
  boolean ok = animando && !seguirCursor ? vistaTorreValida : err == null;

  float progreso = animando ? 1 - vistaTorreT / 24.0 : 1;
  float escala = animando ? 0.72 + 0.28 * sin(progreso * HALF_PI) : 1;
  int alfa = animando ? round(210 * vistaTorreT / 24.0) : 135;

  // Las zonas de exclusion se muestran solo mientras T mantiene activa la vista.
  if (seguirCursor) dibujarZonasProhibidasTorreta();

  stroke(ok ? color(120, 255, 140, alfa) : color(255, 80, 80, alfa));
  strokeWeight(2);
  ellipse(x, y, 2 * ALCANCE_TORRETA * escala, 2 * ALCANCE_TORRETA * escala);
  noStroke();
  fill(ok ? color(120, 255, 140, alfa) : color(255, 80, 80, alfa));
  rect(x, y, 30 * escala, 30 * escala);

  // El costo y los recursos ya están en el HUD; solo se conserva el aviso de ubicación inválida.
  if (!ok && err.length() > 0)
    texto(err, x, y - 28, 15, color(255, 150, 130, alfa), CENTER);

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

// HUD separado del terreno: franja superior para estado y franja inferior para controles.
void dibujarHUD() {
  rectMode(CORNER);
  noStroke();
  fill(9, 15, 19, 248);
  rect(0, 0, width, 76);
  fill(70, 190, 135);
  rect(0, 74, width, 2);

  float margen = 24;
  float x = margen;
  panelUI(x, 10, 190, 54);
  texto("JUGADOR", x + 12, 18, 13, color(175, 195, 205), LEFT);
  barra(x + 12, 38, 112, 13, jugador.vida / (float) jugador.vidaMax, color(220, 65, 75));
  texto(max(0, jugador.vida) + " / " + jugador.vidaMax, x + 176, 44, 16, color(255), RIGHT);
  x += 202;

  panelUI(x, 10, 190, 54);
  texto("TORRE", x + 12, 18, 13, color(175, 195, 205), LEFT);
  if (torre != null) {
    barra(x + 12, 38, 112, 13, torre.vida / (float) torre.vidaMax, color(105, 155, 205));
    texto(max(0, torre.vida) + " / " + torre.vidaMax, x + 176, 44, 16, color(255), RIGHT);
  } else texto("DESTRUIDA", x + 176, 44, 16, color(255, 105, 105), RIGHT);
  x += 202;

  panelUI(x, 10, 142, 54);
  texto("OLEADA", x + 12, 18, 13, color(175, 195, 205), LEFT);
  texto(str(oleada), x + 12, 46, 23, color(255, 220, 105), LEFT);
  x += 154;

  panelUI(x, 10, 148, 54);
  texto("PUNTAJE", x + 12, 18, 13, color(175, 195, 205), LEFT);
  texto(str(puntaje), x + 12, 46, 21, color(245), LEFT);
  x += 160;

  float maderaW = min(220, max(170, width * 0.13));
  float mx = width - margen - maderaW;
  panelUI(mx, 7, maderaW, 62);
  texto("MADERA", mx + 14, 19, 14, color(255, 215, 145), LEFT);
  texto(round(madera) + " / " + round(MADERA_MAXIMA), mx + maderaW - 14, 20, 18,
    madera < COSTO_BARRERA_MADERA ? color(255, 125, 105) : color(255, 240, 205), RIGHT);
  barra(mx + 14, 43, maderaW - 28, 12, madera / MADERA_MAXIMA, color(190, 135, 75));

  float recursosX = max(x + 190, mx - 330);
  float recursosW = max(0, mx - recursosX - 10);
  if (recursosW >= 210) {
    float cardW = (recursosW - 12) / 2.0;
    panelUI(recursosX, 10, cardW, 54);
    texto("MONEDAS", recursosX + 10, 22, 12, color(175, 195, 205), LEFT);
    texto("$" + monedas, recursosX + 10, 47, 19,
      dineroFlashT > 0 ? color(255, 245, 145) : color(130, 235, 165), LEFT);
    float matX = recursosX + cardW + 12;
    panelUI(matX, 10, cardW, 54);
    texto("MATERIALES", matX + 10, 22, 12, color(175, 195, 205), LEFT);
    texto(str(materiales), matX + 10, 47, 19, color(175, 220, 255), LEFT);
  } else if (recursosW > 80) {
    panelUI(recursosX, 10, recursosW, 54);
    texto("$" + monedas + "   |   MAT " + materiales, recursosX + 10, 39, 15,
      color(190, 230, 195), LEFT);
  }

  panelUI(x + 8, 10, 170, 54);
  if (jugador.arma instanceof ArmaDeFuego) {
    texto("MUNICION", x + 20, 22, 12, color(175, 195, 205), LEFT);
    texto(jugador.municion + " / " + jugador.municionMax, x + 20, 47, 19,
      jugador.municion < 15 ? color(255, 125, 110) : color(255, 230, 165), LEFT);
  } else {
    texto("ARMA EQUIPADA", x + 20, 22, 12, color(175, 195, 205), LEFT);
    texto(jugador.arma.nombre.toUpperCase(), x + 20, 47, 17, color(235, 220, 190), LEFT);
  }

  if (avisoT > 0) texto("LA TORRE CAYO", width/2, height*0.40, 40,
    color(230, 70, 60, min(255, avisoT*4)), CENTER);
  if (bannerT > 0) {
    texto("OLEADA " + oleada, width/2, height*0.30, 56,
      color(255, 220, 80, min(255, bannerT*4)), CENTER);
    if (oleadaConJefe) texto("JEFE A LA VISTA", width/2, height*0.30 + 50, 24,
      color(230, 70, 90, min(255, bannerT*4)), CENTER);
  } else if (estado == JUEGO && zombies.isEmpty() && oleada > 0) {
    texto("SIGUIENTE OLEADA EN " + ceil(cuentaAtras/60.0),
      width/2, height*0.30, 22, color(255), CENTER);
  }

  if (estado == JUEGO || estado == PAUSA) dibujarPanelControles();
  if (gastoT > 0) {
    float avance = 1 - gastoT / 48.0;
    int alfa = round(255 * gastoT / 48.0);
    texto("-$" + gastoMonto, gastoX, gastoY - 18 - avance * 28, 16,
      color(255, 238, 150, alfa), CENTER);
    gastoT--;
  }
  if (dineroFlashT > 0) dineroFlashT--;
  rectMode(CENTER);
}

void panelUI(float x, float y, float w, float h) {
  rectMode(CORNER);
  noStroke();
  fill(22, 31, 37, 245);
  rect(x, y, w, h, 8);
  fill(255, 255, 255, 12);
  rect(x + 1, y + 1, w - 2, 1);
}

void dibujarPanelControles() {
  float alto = 82;
  float y = height - alto;
  rectMode(CORNER);
  noStroke();
  fill(9, 15, 19, 250);
  rect(0, y, width, alto);
  fill(70, 190, 135);
  rect(0, y, width, 2);

  float pad = 20;
  float col = (width - pad * 2) / 7.0;
  String mover = "" + Character.toUpperCase(jugador.controles.get("arriba"))
    + Character.toUpperCase(jugador.controles.get("izquierda"))
    + Character.toUpperCase(jugador.controles.get("abajo"))
    + Character.toUpperCase(jugador.controles.get("derecha"));
  controlUI(pad, y + 17, "MOVIMIENTO", mover, "Mover al jugador");
  controlUI(pad + col, y + 17, "ATAQUE", "CLICK IZQ.",
    modoBarrera ? "Arrastrar para construir" : "Atacar con el arma");

  String teclaAlcance = str(Character.toUpperCase(jugador.controles.get("alcance")));
  controlUI(pad + col * 2, y + 17, "TORRETAS", "CLICK DER. / " + teclaAlcance,
    "Construir / ver alcance");

  char saltoChar = jugador.controles.get("saltar");
  String salto = saltoChar == ' ' ? "ESPACIO" : str(Character.toUpperCase(saltoChar));
  controlUI(pad + col * 3, y + 17, "SALTO", salto, "Cruzar barreras");

  String teclaBarrera = str(Character.toUpperCase(jugador.controles.get("barrera")));
  controlUI(pad + col * 4, y + 17, "BARRERAS", teclaBarrera,
    modoBarrera ? "Izq construir / der quitar" : "Activar construccion");

  String teclaTorre = str(Character.toUpperCase(jugador.controles.get("torre")));
  String teclaTienda = str(Character.toUpperCase(jugador.controles.get("tienda")));
  String contexto = torre == null ? str(Character.toUpperCase(TECLA_RECONSTRUIR_TORRE)) + " / P"
    : (jugador.enTorre ? teclaTienda + " / " + teclaTorre + " / P" : teclaTorre + " / P");
  String ayudaTorre = torre == null ? "Reconstruir / pausa"
    : (jugador.enTorre ? "Tienda / bajar / pausa" : "Subir / pausa");
  controlUI(pad + col * 5, y + 17, "TORRE / MENU", contexto, ayudaTorre);

  String armas = jugador.armas.size() > 1 ? "1-" + min(9, jugador.armas.size()) : "—";
  controlUI(pad + col * 6, y + 17, "ARMAS", armas, "Cambiar arma equipada");
  rectMode(CENTER);
}

void controlUI(float x, float y, String titulo, String tecla, String ayuda) {
  texto(titulo, x, y, 14, color(135, 195, 165), LEFT);
  textSize(15);
  float anchoTecla = min(150, max(76, textWidth(tecla) + 24));
  noStroke();
  fill(54, 75, 68);
  rectMode(CORNER);
  rect(x, y + 12, anchoTecla, 27, 5);
  texto(tecla, x + anchoTecla/2, y + 25, 16, color(255), CENTER);
  texto(ayuda, x, y + 53, 13, color(190, 205, 205), LEFT);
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
  float jugarY=height*0.44, tutorialY=height*0.52, editorY=height*0.61, rankingY=height*0.72;
  float rankingW=min(250, (width-64)/2.0);
  float personalX=width/2-rankingW/2-9, generalX=width/2+rankingW/2+9;
  texto("TOWER DEFENSE",width/2,tituloY+p,58,color(120,220,90),CENTER);
  texto("ZOMBIES",width/2,zombieY-p,74,color(220,60,60),CENTER);
  texto("Facundo Vattino & Santiago Villarroel",width/2,autoresY,14,color(190),CENTER);

  boolean hJ=abs(mouseX-width/2)<130 && abs(mouseY-jugarY)<25;
  rectMode(CENTER); fill(hJ?color(90,190,80):color(50,120,55)); stroke(20); strokeWeight(3);
  rect(width/2,jugarY,260,50); noStroke(); texto("JUGAR",width/2,jugarY,24,color(255),CENTER);

  boolean hT=abs(mouseX-width/2)<130 && abs(mouseY-tutorialY)<21;
  fill(hT?color(70,150,115):color(40,100,78)); stroke(20);
  rect(width/2,tutorialY,260,42); noStroke();
  texto("TUTORIAL",width/2,tutorialY,19,color(255),CENTER);

  boolean hE=abs(mouseX-width/2)<145 && abs(mouseY-editorY)<23;
  fill(hE?color(190,130,55):color(115,85,42)); stroke(20);
  rect(width/2,editorY,290,44); noStroke();
  texto("CREAR ARMAS / ZOMBIS",width/2,editorY,16,color(255),CENTER);

  boolean hP=abs(mouseX-personalX)<rankingW/2 && abs(mouseY-rankingY)<22;
  fill(hP?color(80,125,85):color(45,85,55)); stroke(20);
  rect(personalX,rankingY,rankingW,42); noStroke();
  texto("RANKING PERSONAL",personalX,rankingY,14,color(255),CENTER);

  boolean hG=abs(mouseX-generalX)<rankingW/2 && abs(mouseY-rankingY)<22;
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
    width/2,height*0.89,13,remapIdx>=0?color(255,220,80):color(170),CENTER);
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
  if (tutorialActivo && tutorialPaso == 7 && mouseButton == LEFT) {
    float pw=min(900,width-40), px=(width-pw)/2, py=88;
    if(mouseX>px+pw-220 && mouseX<px+pw-24 && mouseY>py+126 && mouseY<py+162) {
      finalizarTutorial();
      return;
    }
  }
  if(estado==MENU) {
    float jugarY=height*0.44, tutorialY=height*0.52, editorY=height*0.61, rankingY=height*0.72;
    float rankingW=min(250, (width-64)/2.0);
    float personalX=width/2-rankingW/2-9, generalX=width/2+rankingW/2+9;
    if(remapIdx<0 && abs(mouseX-width/2)<130 && abs(mouseY-jugarY)<25) {
      entradaJugador=baseDatos.jugadorActual; rankingPersonalPendiente=false; estado=IDENTIDAD;
    } else if(remapIdx<0 && abs(mouseX-width/2)<130 && abs(mouseY-tutorialY)<21) {
      tutorialPendienteIdentidad=true; entradaJugador=baseDatos.jugadorActual; rankingPersonalPendiente=false; estado=IDENTIDAD;
    } else if(abs(mouseX-width/2)<145 && abs(mouseY-editorY)<23) {
      tipoCreacion="ARMA"; abrirEditor();
    } else if(remapIdx<0 && abs(mouseX-personalX)<rankingW/2 && abs(mouseY-rankingY)<22) {
      abrirRankingPersonal();
    } else if(remapIdx<0 && abs(mouseX-generalX)<rankingW/2 && abs(mouseY-rankingY)<22) {
      abrirRankingGeneral();
    }
    return;
  }
  if(estado==EDITOR) {
    if(mouseX>=EDITOR_X && mouseX<=EDITOR_X+EDITOR_W && mouseY>=EDITOR_Y && mouseY<=EDITOR_Y+EDITOR_H) {
      trazoActualEditor=new ArrayList<PVector>(); trazoActualEditor.add(new PVector(mouseX,mouseY)); trazosEditor.add(trazoActualEditor);
    } else if(mouseX>=38 && mouseX<=237 && mouseY>=205 && mouseY<=205+27*atributosCreacion.length) {
      int idx=constrain(floor((mouseY-205)/27),0,atributosCreacion.length-1);
      atributoSeleccionado=idx;
      if(mouseX>=185) modificarAtributo(idx,mouseButton==RIGHT?-1:1);
    }
    return;
  }
  if(estado==TIENDA) { if(mouseButton==LEFT) { tienda.click(); baseDatos.guardarPartida(false); } return; }
  if(estado==JUEGO && modoBarrera && mouseButton==RIGHT) {
    desmontarBarreraEnCursor();
    return;
  }
  if(estado==JUEGO && !modoBarrera && mouseButton==RIGHT) {
    String error = motivoTorreta(mouseX, mouseY);
    mostrarAnimacionTorreta(mouseX, mouseY, error);
    if(error == null) {
      monedas-=COSTO_TORRE; torres.add(new Torre(mouseX,mouseY));
      registrarGasto(COSTO_TORRE, mouseX, mouseY);
    }
  }
}
void mouseDragged() {
  if(estado==EDITOR && trazoActualEditor!=null && mouseX>=EDITOR_X && mouseX<=EDITOR_X+EDITOR_W &&
      mouseY>=EDITOR_Y && mouseY<=EDITOR_Y+EDITOR_H) {
    if(dist(mouseX,mouseY,trazoActualEditor.get(trazoActualEditor.size()-1).x,
      trazoActualEditor.get(trazoActualEditor.size()-1).y)>2) trazoActualEditor.add(new PVector(mouseX,mouseY));
  }
}
void mouseReleased() { if(estado==EDITOR) trazoActualEditor=null; ultimaColumnaBarrera=-1; ultimaFilaBarrera=-1; }
void keyPressed() {
  boolean enter=(key==ENTER || key==RETURN); char k=Character.toLowerCase(key);
  if(tutorialActivo && key==ESC) { key=0; finalizarTutorial(); return; }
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
    if(key==ESC) { key=0; rankingPersonalPendiente=false; tutorialPendienteIdentidad=false; estado=MENU; return; }
    if(key==BACKSPACE) { if(entradaJugador.length()>0) entradaJugador=entradaJugador.substring(0,entradaJugador.length()-1); }
    else if(enter) {
      if(entradaJugador.trim().length()>0) {
        baseDatos.registrarJugador(entradaJugador);
        if (rankingPersonalPendiente) {
          abrirRankingPersonal();
        } else if (tutorialPendienteIdentidad) {
          tutorialPendienteIdentidad=false;
          iniciarTutorialPartida();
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
    if(tutorialActivo) actualizarTutorial();
  }
  if((estado==JUEGO || estado==TIENDA) && k>='1' && k<='9') {
    jugador.equipar(k-'1');
    if(estado==TIENDA) baseDatos.guardarPartida(false);
  }
  if(estado==JUEGO && k==jugador.controles.get("barrera") && nueva) {
    modoBarrera=!modoBarrera;
    ultimaColumnaBarrera=-1; ultimaFilaBarrera=-1;
    if (!modoBarrera) finalizarEdicionBarrera();
  }
  teclas.put(k,true);
}
void keyReleased() { if (key != CODED) teclas.put(Character.toLowerCase(key), false); }


void exit() {
  if(baseDatos!=null && (estado==JUEGO || estado==PAUSA || estado==TIENDA)) baseDatos.guardarPartida(false);
  if(baseDatos!=null) baseDatos.cerrar();
  super.exit();
}
