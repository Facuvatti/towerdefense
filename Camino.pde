// Una unica grilla compartida de celdas bloqueadas para todos los zombies.
// La ocupacion cambia por celda al construir o destruir una barrera.
// Cada zombie elige su objetivo en cada actualizacion y consulta esta grilla
// para mantener su propio recorrido hacia ese objetivo.

final int CELDA = 8;
int cols, filas;
boolean[] bloqueada;  // grilla comun: true unicamente en celdas ocupadas por barreras
Barrera[] barreraPorCelda;
int cantidadBarrerasEnMapa = 0;
int revisionMapaBarrera = 0;
boolean cambiosBarreraPendientes = false;

final int[] DIR_X = {0, 1, 1, 1, 0, -1, -1, -1};
final int[] DIR_Y = {-1, -1, 0, 1, 1, 1, 0, -1};

class NodoAStar implements Comparable<NodoAStar> {
  int indice, costo, prioridad;

  NodoAStar(int indice, int costo, int prioridad) {
    this.indice = indice;
    this.costo = costo;
    this.prioridad = prioridad;
  }

  public int compareTo(NodoAStar otro) {
    if (prioridad != otro.prioridad) return prioridad - otro.prioridad;
    return otro.costo - costo;
  }
}

// Ruta persistente y exclusiva de un zombie.
class CaminoZombie {
  int[] celdas = new int[0];
  int siguiente = 1;
  int revision = -1;
  int celdaObjetivo = -1;
  Entidad objetivo = null;
  boolean rutaParcial = false;

  void recalcular(Zombie zombie, Entidad nuevoObjetivo) {
    objetivo = nuevoObjetivo;
    revision = revisionMapaBarrera;
    celdaObjetivo = nuevoObjetivo == null ? -1 : celdaDePosicion(nuevoObjetivo.pos);
    rutaParcial = false;
    // Si el trayecto esta libre, perseguir la posicion real del objetivo sin waypoints.
    // A* se reserva para los zombies a los que una barrera les corta el paso.
    boolean necesitaRodeo = nuevoObjetivo != null && hayBarreras() &&
      !trayectoDirectoLibre(zombie.pos, nuevoObjetivo.pos, zombie.radio);
    if (zombie.volador || !necesitaRodeo) {
      celdas = new int[0];
    } else {
      celdas = calcularRutaAStar(zombie, nuevoObjetivo);
      // Si el ultimo waypoint no alcanza la zona del objetivo, es un tramo parcial:
      // al terminarlo, el zombie se dirige directamente contra la barrera.
      rutaParcial = celdas.length > 0 &&
        !celdaEsObjetivo(celdas[celdas.length - 1], zombie, nuevoObjetivo);
    }
    int celdaActual = celdaDePosicion(zombie.pos);
    siguiente = celdas.length > 0 && celdaActual != celdas[0]
      ? 0 : (celdas.length > 1 ? 1 : celdas.length);
  }

  PVector direccion(Zombie zombie, Entidad objetivoActual) {
    if (celdas == null || celdas.length == 0) return direccionDirecta(zombie, objetivoActual);

    int celdaActual = celdaDePosicion(zombie.pos);
    while (siguiente < celdas.length) {
      PVector centro = centroDeCelda(celdas[siguiente]);
      if (celdaActual == celdas[siguiente] ||
          PVector.dist(zombie.pos, centro) <= CELDA * 0.38) {
        siguiente++;
      } else {
        break;
      }
    }

    // Al alcanzar el ultimo nodo, se corrige la aproximacion hacia el objetivo real.
    if (siguiente >= celdas.length) return direccionDirecta(zombie, objetivoActual);

    PVector destino = centroDeCelda(celdas[siguiente]);
    PVector direccion = PVector.sub(destino, zombie.pos);
    if (direccion.magSq() < 0.001) return direccionDirecta(zombie, objetivoActual);
    return direccion.normalize();
  }

  PVector direccionDirecta(Zombie zombie, Entidad objetivoActual) {
    if (objetivoActual == null) return new PVector();
    PVector d = PVector.sub(objetivoActual.pos, zombie.pos);
    if (d.magSq() > 0.001) d.normalize();
    return d;
  }
}

void iniciarCampo() {
  cols = ceil(width / (float) CELDA);
  filas = ceil(height / (float) CELDA);
  bloqueada = new boolean[cols * filas];
  barreraPorCelda = new Barrera[cols * filas];
  cantidadBarrerasEnMapa = 0;
  revisionMapaBarrera = 0;
  cambiosBarreraPendientes = false;
}

boolean hayBarreras() {
  return cantidadBarrerasEnMapa > 0;
}

int indiceCelda(int columna, int fila) {
  if (bloqueada == null || columna < 0 || fila < 0 ||
      columna >= cols || fila >= filas) return -1;
  return fila * cols + columna;
}

boolean hayBarreraEnCelda(int columna, int fila) {
  int indice = indiceCelda(columna, fila);
  return indice >= 0 && bloqueada[indice];
}

Barrera obtenerBarreraEnCelda(int columna, int fila) {
  int indice = indiceCelda(columna, fila);
  return indice >= 0 ? barreraPorCelda[indice] : null;
}

// Modifica una sola celda de la grilla comun cuando se coloca un bloque.
void registrarBarrera(Barrera b) {
  int indice = indiceCelda(b.columna, b.fila);
  if (indice < 0 || bloqueada[indice]) return;
  bloqueada[indice] = true;
  barreraPorCelda[indice] = b;
  cantidadBarrerasEnMapa++;
  if (modoBarrera) cambiosBarreraPendientes = true;
  else revisionMapaBarrera++;
}

// Al romperse un bloque, libera solamente su propia celda.
// Los zombies detectan el cambio de revision y actualizan su recorrido.
void quitarBarrera(Barrera b) {
  int indice = indiceCelda(b.columna, b.fila);
  if (indice < 0 || !bloqueada[indice] || barreraPorCelda[indice] != b) return;
  bloqueada[indice] = false;
  barreraPorCelda[indice] = null;
  cantidadBarrerasEnMapa = max(0, cantidadBarrerasEnMapa - 1);
  if (modoBarrera) cambiosBarreraPendientes = true;
  else revisionMapaBarrera++;
}

// Publica una sola revision cuando termina la edicion, sin recalcular rutas
// por cada bloque agregado o retirado durante el modo de construccion.
void finalizarEdicionBarrera() {
  if (!cambiosBarreraPendientes) return;
  revisionMapaBarrera++;
  cambiosBarreraPendientes = false;
}

int celdaDePosicion(PVector posicion) {
  int x = constrain(floor(posicion.x / CELDA), 0, cols - 1);
  int y = constrain(floor(posicion.y / CELDA), 0, filas - 1);
  return y * cols + x;
}

PVector centroDeCelda(int indice) {
  int x = indice % cols;
  int y = indice / cols;
  return new PVector(x * CELDA + CELDA * 0.5, y * CELDA + CELDA * 0.5);
}

// Si un zombie aparece junto al borde o dentro de una celda no transitable,
// se lo conecta con la celda transitable mas cercana de esta misma grilla.
int buscarInicioRuta(PVector posicion, float radio) {
  int centroX = constrain(floor(posicion.x / CELDA), 0, cols - 1);
  int centroY = constrain(floor(posicion.y / CELDA), 0, filas - 1);
  int maxRango = max(max(centroX, cols - 1 - centroX),
                     max(centroY, filas - 1 - centroY)) + 1;

  for (int rango = 0; rango < maxRango; rango++) {
    int mejor = -1;
    float menorDistancia = Float.MAX_VALUE;
    int xMin = max(0, centroX - rango);
    int xMax = min(cols - 1, centroX + rango);
    int yMin = max(0, centroY - rango);
    int yMax = min(filas - 1, centroY + rango);

    // Revisa el perimetro del anillo, sin volver a recorrer su interior.
    for (int x = xMin; x <= xMax; x++) {
      int arriba = yMin * cols + x;
      if (celdaTransitable(arriba, radio)) {
        float d = PVector.dist(posicion, centroDeCelda(arriba));
        if (d < menorDistancia) { menorDistancia = d; mejor = arriba; }
      }
      if (yMax != yMin) {
        int abajo = yMax * cols + x;
        if (celdaTransitable(abajo, radio)) {
          float d = PVector.dist(posicion, centroDeCelda(abajo));
          if (d < menorDistancia) { menorDistancia = d; mejor = abajo; }
        }
      }
    }
    for (int y = yMin + 1; y < yMax; y++) {
      int izquierda = y * cols + xMin;
      if (celdaTransitable(izquierda, radio)) {
        float d = PVector.dist(posicion, centroDeCelda(izquierda));
        if (d < menorDistancia) { menorDistancia = d; mejor = izquierda; }
      }
      if (xMax != xMin) {
        int derecha = y * cols + xMax;
        if (celdaTransitable(derecha, radio)) {
          float d = PVector.dist(posicion, centroDeCelda(derecha));
          if (d < menorDistancia) { menorDistancia = d; mejor = derecha; }
        }
      }
    }
    if (mejor >= 0) return mejor;
  }
  return celdaDePosicion(posicion);
}

// La celda mantiene exactamente el tamano y origen de la grilla de barreras.
// La transitable depende del radio del zombie, no de un margen global arbitrario.
boolean celdaTransitable(int indice, float radio) {
  int x = indice % cols;
  int y = indice / cols;
  float px = x * CELDA + CELDA * 0.5;
  float py = y * CELDA + CELDA * 0.5;

  if (px < radio || px > width - radio ||
      py < 48 + radio || py > height - radio) return false;

  int rango = ceil(radio / CELDA) + 1;
  float radio2 = radio * radio;

  for (int by = max(0, y - rango); by <= min(filas - 1, y + rango); by++) {
    for (int bx = max(0, x - rango); bx <= min(cols - 1, x + rango); bx++) {
      int indiceBloque = by * cols + bx;
      if (!bloqueada[indiceBloque]) continue;
      Barrera b = barreraPorCelda[indiceBloque];
      if (b == null) continue;

      float qx = constrain(px, b.minX, b.maxX);
      float qy = constrain(py, b.minY, b.maxY);
      float dx = px - qx;
      float dy = py - qy;
      if (dx * dx + dy * dy < radio2) return false;
    }
  }
  return true;
}

boolean celdaEsObjetivo(int indice, Zombie zombie, Entidad objetivo) {
  PVector centro = centroDeCelda(indice);
  float alcance = zombie.radio + objetivo.radio + CELDA * 0.72;
  return PVector.dist(centro, objetivo.pos) <= alcance;
}

// Comprueba el segmento real contra los bloques cuadrados de la grilla.
// Si no hay un bloque en el trayecto, no hace falta desviar al zombie con A*.
boolean trayectoDirectoLibre(PVector origen, PVector destino, float radio) {
  float distancia = PVector.dist(origen, destino);
  int muestras = max(1, ceil(distancia / (CELDA * 0.5)));
  int rango = ceil(radio / CELDA) + 1;
  float radio2 = radio * radio;

  for (int i = 1; i <= muestras; i++) {
    float t = i / (float) muestras;
    float px = lerp(origen.x, destino.x, t);
    float py = lerp(origen.y, destino.y, t);
    int columna = floor(px / CELDA);
    int fila = floor(py / CELDA);

    for (int y = max(0, fila - rango); y <= min(filas - 1, fila + rango); y++) {
      for (int x = max(0, columna - rango); x <= min(cols - 1, columna + rango); x++) {
        int indiceBloque = indiceCelda(x, y);
        if (indiceBloque < 0 || !bloqueada[indiceBloque]) continue;
        Barrera b = barreraPorCelda[indiceBloque];
        if (b == null) continue;

        float qx = constrain(px, b.minX, b.maxX);
        float qy = constrain(py, b.minY, b.maxY);
        float dx = px - qx;
        float dy = py - qy;
        if (dx * dx + dy * dy < radio2) return false;
      }
    }
  }
  return true;
}

int heuristicaRuta(int desde, int hasta, float radioObjetivo) {
  int x1 = desde % cols, y1 = desde / cols;
  int x2 = hasta % cols, y2 = hasta / cols;
  int dx = abs(x1 - x2);
  int dy = abs(y1 - y2);
  int diagonal = min(dx, dy);
  int recto = max(dx, dy) - diagonal;
  int distancia = diagonal * 14 + recto * 10;
  int margen = ceil(radioObjetivo / CELDA) * 14;
  return max(0, distancia - margen);
}

// A*: una busqueda independiente por zombie, con costo diagonal 14 y recto 10.
int[] calcularRutaAStar(Zombie zombie, Entidad objetivo) {
  if (cols <= 0 || filas <= 0 || objetivo == null) return new int[0];

  int total = cols * filas;
  int inicio = buscarInicioRuta(zombie.pos, zombie.radio);
  int destinoAprox = celdaDePosicion(objetivo.pos);

  int[] padre = new int[total];
  int[] costo = new int[total];
  boolean[] cerrado = new boolean[total];
  for (int i = 0; i < total; i++) {
    padre[i] = -1;
    costo[i] = Integer.MAX_VALUE;
  }

  java.util.PriorityQueue<NodoAStar> abiertos =
    new java.util.PriorityQueue<NodoAStar>();

  costo[inicio] = 0;
  abiertos.add(new NodoAStar(inicio, 0,
    heuristicaRuta(inicio, destinoAprox, zombie.radio + objetivo.radio + CELDA * 0.72)));

  int meta = -1;
  // Limita el trabajo por zombie para que un objetivo encerrado no provoque
  // una busqueda exhaustiva de toda la grilla en un mismo frame.
  int limiteExpansiones = min(total, max(512, min(1200, total / 4)));
  int expansiones = 0;

  // Mejor celda alcanzable hasta ahora: sirve como destino parcial si no hay
  // una ruta completa o si se alcanza el presupuesto de busqueda.
  int mejorParcial = inicio;
  float mejorDistancia = PVector.dist(centroDeCelda(inicio), objetivo.pos);

  while (!abiertos.isEmpty() && expansiones < limiteExpansiones) {
    NodoAStar nodo = abiertos.poll();
    int actual = nodo.indice;
    if (cerrado[actual] || nodo.costo != costo[actual]) continue;
    cerrado[actual] = true;
    expansiones++;

    float distanciaObjetivo = PVector.dist(centroDeCelda(actual), objetivo.pos);
    if (distanciaObjetivo < mejorDistancia - 0.01 ||
        (abs(distanciaObjetivo - mejorDistancia) <= 0.01 &&
         costo[actual] < costo[mejorParcial])) {
      mejorDistancia = distanciaObjetivo;
      mejorParcial = actual;
    }

    if (celdaEsObjetivo(actual, zombie, objetivo) &&
        (actual == inicio || celdaTransitable(actual, zombie.radio))) {
      meta = actual;
      break;
    }

    int x = actual % cols;
    int y = actual / cols;
    for (int d = 0; d < 8; d++) {
      int nx = x + DIR_X[d];
      int ny = y + DIR_Y[d];
      if (nx < 0 || ny < 0 || nx >= cols || ny >= filas) continue;

      int vecino = ny * cols + nx;
      if (cerrado[vecino] || !celdaTransitable(vecino, zombie.radio)) continue;

      // No permite cortar esquinas: las dos celdas laterales tambien deben ser transitables.
      boolean diagonal = DIR_X[d] != 0 && DIR_Y[d] != 0;
      if (diagonal) {
        int lateralX = y * cols + nx;
        int lateralY = ny * cols + x;
        if (!celdaTransitable(lateralX, zombie.radio) ||
            !celdaTransitable(lateralY, zombie.radio)) continue;
      }

      int nuevoCosto = costo[actual] + (diagonal ? 14 : 10);
      if (nuevoCosto >= costo[vecino]) continue;

      costo[vecino] = nuevoCosto;
      padre[vecino] = actual;
      int prioridad = nuevoCosto +
        heuristicaRuta(vecino, destinoAprox, zombie.radio + objetivo.radio + CELDA * 0.72);
      abiertos.add(new NodoAStar(vecino, nuevoCosto, prioridad));
    }
  }

  // Si no puede llegar por un pasillo, no queda inmovil: sigue la mejor ruta
  // parcial hasta acercarse al obstaculo y luego avanza directo para golpearlo.
  if (meta < 0) meta = mejorParcial;

  int cantidad = 0;
  for (int celda = meta; celda >= 0; celda = padre[celda]) cantidad++;
  int[] resultado = new int[cantidad];
  int indice = cantidad - 1;
  for (int celda = meta; celda >= 0; celda = padre[celda])
    resultado[indice--] = celda;
  return resultado;
}
