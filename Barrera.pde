// Barreras construidas como bloques individuales alineados con la grilla de navegación.

final float HUECO = 32;
final float COSTO_BARRERA_MADERA = 8;

class Barrera extends Entidad {
  int columna, fila;
  ArrayList<PVector> puntos = new ArrayList<PVector>();
  float minX, minY, maxX, maxY;
  float cx, cy;   // punto de la cara del bloque más cercana a la entidad

  Barrera(int columna, int fila) {
    super(columna * CELDA + CELDA/2.0, fila * CELDA + CELDA/2.0,
          CELDA/2.0, 55, 0, 0);
    this.columna = columna;
    this.fila = fila;
    minX = columna * CELDA;
    minY = fila * CELDA;
    maxX = minX + CELDA;
    maxY = minY + CELDA;
    cx = pos.x; cy = pos.y;
    puntos.add(pos.copy());   // se conserva para emitir astillas al destruir el bloque
  }

  boolean solida() { return !murio(); }

  boolean lejos(PVector p, float margen) {
    return p.x < minX - margen || p.x > maxX + margen
        || p.y < minY - margen || p.y > maxY + margen;
  }

  // Distancia desde un punto hasta el borde del bloque cuadrado.
  float distancia(PVector p) {
    cx = constrain(p.x, minX, maxX);
    cy = constrain(p.y, minY, maxY);
    float dx = p.x - cx, dy = p.y - cy;
    return sqrt(dx*dx + dy*dy);
  }

  // Colisión círculo-cuadrado: expulsa al zombie o al jugador fuera de la celda.
  boolean empujar(Entidad e) {
    if (!solida() || lejos(e.pos, e.radio)) return false;

    float qx = constrain(e.pos.x, minX, maxX);
    float qy = constrain(e.pos.y, minY, maxY);
    float dx = e.pos.x - qx, dy = e.pos.y - qy;
    float d = sqrt(dx*dx + dy*dy);

    // Si el centro quedó dentro del bloque, elegir la cara más cercana para expulsarlo.
    if (d < 0.001) {
      float izq = abs(e.pos.x - minX), der = abs(maxX - e.pos.x);
      float arriba = abs(e.pos.y - minY), abajo = abs(maxY - e.pos.y);
      float menor = min(min(izq, der), min(arriba, abajo));
      if (menor == izq) { qx = minX; qy = e.pos.y; dx = -1; dy = 0; }
      else if (menor == der) { qx = maxX; qy = e.pos.y; dx = 1; dy = 0; }
      else if (menor == arriba) { qx = e.pos.x; qy = minY; dx = 0; dy = -1; }
      else { qx = e.pos.x; qy = maxY; dx = 0; dy = 1; }
      d = 0;
    } else {
      dx /= d; dy /= d;
    }

    cx = qx; cy = qy;
    if (d >= e.radio) return false;
    float empuje = e.radio - d + 0.2;
    e.pos.add(dx * empuje, dy * empuje);
    return true;
  }

  void mostrar() {
    if (!solida()) return;
    color base = flash > 0 ? color(255) : color(145, 101, 58);
    rectMode(CENTER); noStroke();
    fill(0, 85); rect(pos.x + 1, pos.y + 1, CELDA, CELDA);
    fill(base); rect(pos.x, pos.y, CELDA, CELDA);
    fill(lerpColor(base, color(235, 190, 120), 0.28));
    rect(pos.x, pos.y - CELDA*0.22, CELDA - 2, 1);
    fill(lerpColor(base, color(45, 30, 18), 0.35));
    rect(pos.x, pos.y + CELDA*0.25, CELDA - 2, 1);
    barraVida();
  }
}

// --- Construcción por bloques: se permite arrastrar, pero cada celda admite uno solo. ---
boolean esperarSoltar = false; // compatibilidad con partidas guardadas antiguas
int ultimaColumnaBarrera = -1;
int ultimaFilaBarrera = -1;
String avisoBarrera = "";
int avisoBarreraT = 0;

String motivoInvalido(int columna, int fila) {
  float x0 = columna * CELDA, y0 = fila * CELDA;
  if (x0 < 0 || y0 < 48 || x0 + CELDA > width || y0 + CELDA > height)
    return "Fuera del mapa";
  PVector centro = new PVector(x0 + CELDA/2.0, y0 + CELDA/2.0);
  if (torre != null && PVector.dist(centro, torre.pos) < torre.radio + HUECO)
    return "Muy cerca de la torre";
  if (torre == null && PVector.dist(centro, new PVector(width/2.0, CENTRO_Y)) < 58 + CELDA)
    return "Espacio reservado para reconstruir la torre";
  for (Torre t : torres)
    if (PVector.dist(centro, t.pos) < t.radio + HUECO) return "Muy cerca de una torreta";
  if (PVector.dist(centro, jugador.pos) < jugador.radio + CELDA)
    return "Muy cerca tuyo";
  for (Zombie z : zombies) {
    if (z.murio()) continue;
    float qx = constrain(z.pos.x, x0, x0 + CELDA);
    float qy = constrain(z.pos.y, y0, y0 + CELDA);
    float dx = z.pos.x - qx;
    float dy = z.pos.y - qy;
    if (dx * dx + dy * dy < z.radio * z.radio) return "Hay un zombie en esa celda";
  }
  return null;
}

void avisar(String s) {
  avisoBarrera = s;
  avisoBarreraT = 70;
}

void desmontarBarreraEnCursor() {
  int columna = floor(mouseX / (float) CELDA);
  int fila = floor(mouseY / (float) CELDA);
  Barrera b = obtenerBarreraEnCelda(columna, fila);
  if (b == null) { avisar("No hay una barrera en esa celda"); return; }

  quitarBarrera(b);
  barreras.remove(b);
  for (PVector p : b.puntos) astillas(p);
  madera = min(MADERA_MAXIMA, madera + COSTO_BARRERA_MADERA * 0.5);
  avisar("Barrera desmontada: +4 madera");
}

void construirBarrera() {
  if (avisoBarreraT > 0) avisoBarreraT--;
  if (!mousePressed || mouseButton != LEFT) {
    ultimaColumnaBarrera = -1; ultimaFilaBarrera = -1;
    return;
  }
  int columna = floor(mouseX / (float) CELDA);
  int fila = floor(mouseY / (float) CELDA);
  if (columna == ultimaColumnaBarrera && fila == ultimaFilaBarrera) return;
  ultimaColumnaBarrera = columna; ultimaFilaBarrera = fila;
  if (hayBarreraEnCelda(columna, fila)) { avisar("Bloque ocupado"); return; }
  if (madera < COSTO_BARRERA_MADERA) { avisar("Sin madera"); return; }

  String err = motivoInvalido(columna, fila);
  if (err != null) { avisar(err); return; }

  Barrera nueva = new Barrera(columna, fila);
  barreras.add(nueva);
  registrarBarrera(nueva);
  madera = max(0, madera - COSTO_BARRERA_MADERA);
}

// Guía visual del perímetro recomendado para reconstruir la torre.
void dibujarContornoGuiaTorre() {
  if (torre != null || estado != JUEGO) return;

  // El perímetro queda a 12 celdas del centro: las barreras no invaden
  // el espacio reservado para la torre y se pueden colocar directamente encima.
  int centroCol = floor((width / 2.0) / CELDA);
  int centroFila = floor(CENTRO_Y / (float) CELDA);
  int radioCeldas = 12;
  int izquierda = centroCol - radioCeldas;
  int derecha = centroCol + radioCeldas - 1;
  int arriba = centroFila - radioCeldas;
  int abajo = centroFila + radioCeldas - 1;

  float pulso = 0.5 + 0.5 * sin(frameCount * 0.075);
  int colocadas = 0;
  int total = radioCeldas * 8 - 4;

  pushStyle();
  rectMode(CORNER);
  for (int x = izquierda; x <= derecha; x++) {
    int[] filasBorde = {arriba, abajo};
    for (int y : filasBorde) {
      boolean puesta = hayBarreraEnCelda(x, y);
      if (puesta) colocadas++;
      noStroke();
      fill(puesta ? color(105, 255, 145, 105) : color(100, 225, 255, 22 + 18 * pulso));
      rect(x * CELDA, y * CELDA, CELDA, CELDA);
      stroke(puesta ? color(145, 255, 170, 230) : color(110, 225, 255, 115 + 95 * pulso));
      strokeWeight(1);
      noFill();
      rect(x * CELDA + 0.5, y * CELDA + 0.5, CELDA - 1, CELDA - 1);
    }
  }
  for (int y = arriba + 1; y < abajo; y++) {
    int[] columnasBorde = {izquierda, derecha};
    for (int x : columnasBorde) {
      boolean puesta = hayBarreraEnCelda(x, y);
      if (puesta) colocadas++;
      noStroke();
      fill(puesta ? color(105, 255, 145, 105) : color(100, 225, 255, 22 + 18 * pulso));
      rect(x * CELDA, y * CELDA, CELDA, CELDA);
      stroke(puesta ? color(145, 255, 170, 230) : color(110, 225, 255, 115 + 95 * pulso));
      strokeWeight(1);
      noFill();
      rect(x * CELDA + 0.5, y * CELDA + 0.5, CELDA - 1, CELDA - 1);
    }
  }
  popStyle();

  pushStyle();
  textAlign(CENTER, CENTER);
  textSize(12);
  fill(150, 235, 255, 170 + 75 * pulso);
  text("CONTORNO DE RECONSTRUCCION  " + colocadas + "/" + total,
    width / 2.0, arriba * CELDA - 13);
  popStyle();
}

// Comprueba si las barreras cerraron un contorno que aísla la celda central del exterior.
boolean contornoTorreCompleto() {
  if (bloqueada == null || cols <= 0 || filas <= 0) return false;
  boolean[] visitada = new boolean[cols * filas];
  int[] cola = new int[cols * filas];
  int inicio = 0, fin = 0;
  for (int x = 0; x < cols; x++) {
    int a = indiceCelda(x, 0), b = indiceCelda(x, filas - 1);
    if (a >= 0 && !bloqueada[a] && !visitada[a]) { visitada[a] = true; cola[fin++] = a; }
    if (b >= 0 && !bloqueada[b] && !visitada[b]) { visitada[b] = true; cola[fin++] = b; }
  }
  for (int y = 0; y < filas; y++) {
    int a = indiceCelda(0, y), b = indiceCelda(cols - 1, y);
    if (a >= 0 && !bloqueada[a] && !visitada[a]) { visitada[a] = true; cola[fin++] = a; }
    if (b >= 0 && !bloqueada[b] && !visitada[b]) { visitada[b] = true; cola[fin++] = b; }
  }
  int[] dx = {-1, 1, 0, 0}, dy = {0, 0, -1, 1};
  while (inicio < fin) {
    int actual = cola[inicio++], x = actual % cols, y = actual / cols;
    for (int d = 0; d < 4; d++) {
      int vecino = indiceCelda(x + dx[d], y + dy[d]);
      if (vecino >= 0 && !bloqueada[vecino] && !visitada[vecino]) {
        visitada[vecino] = true; cola[fin++] = vecino;
      }
    }
  }
  int centro = indiceCelda(floor((width/2.0) / CELDA), floor(CENTRO_Y / (float) CELDA));
  return centro >= 0 && !visitada[centro];
}

// La grilla se rasteriza una sola vez y después se dibuja como una imagen.
void crearGrillaBarrera() {
  grillaBarrera = createGraphics(width, height);
  grillaBarrera.beginDraw();
  grillaBarrera.clear();
  grillaBarrera.stroke(225, 245, 220, 52);
  grillaBarrera.strokeWeight(1);
  for (int x = 0; x <= width; x += CELDA) grillaBarrera.line(x, 48, x, height);
  for (int y = 48; y <= height; y += CELDA) grillaBarrera.line(0, y, width, y);
  grillaBarrera.endDraw();
}

void dibujarGrillaBarrera() {
  if (grillaBarrera != null) image(grillaBarrera, 0, 0);
}

void previsualizarBarrera() {
  int columna = floor(mouseX / (float) CELDA);
  int fila = floor(mouseY / (float) CELDA);
  boolean ocupada = hayBarreraEnCelda(columna, fila);
  String err = ocupada ? "Bloque ocupado" : (madera < COSTO_BARRERA_MADERA ? "Sin madera" : motivoInvalido(columna, fila));
  boolean ok = err == null || ocupada;
  float x = columna * CELDA + CELDA/2.0;
  float y = fila * CELDA + CELDA/2.0;

  rectMode(CENTER);
  noStroke();
  fill(ocupada ? color(255, 190, 80, 125) : (ok ? color(110, 255, 135, 100) : color(255, 80, 80, 115)));
  rect(x, y, CELDA, CELDA);
  stroke(ocupada ? color(255, 210, 120, 240) : (ok ? color(145, 255, 165, 230) : color(255, 125, 115, 230)));
  noFill(); rect(x, y, CELDA - 1, CELDA - 1);
  noStroke();

  String info = "IZQ: CONSTRUIR (" + round(COSTO_BARRERA_MADERA) + ")  |  DER: DESMONTAR (+4)  |  MADERA " + round(madera) + " / " + round(MADERA_MAXIMA);
  texto(info, width/2, 62, 13, color(245), CENTER);
  if (avisoBarreraT > 0) texto(avisoBarrera, mouseX, mouseY - 20, 12, color(255, 210, 130), CENTER);
  else if (ocupada) texto("CLICK DERECHO PARA DESMONTAR", mouseX, mouseY - 20, 12, color(255, 220, 145), CENTER);
  else if (!ok) texto(err, mouseX, mouseY - 20, 12, color(255, 145, 130), CENTER);
}

void astillas(PVector p) {
  particulas.emitir(p, 6, color(150, 105, 60), 0.5, 3, 4, 25, 0, PI);
}
