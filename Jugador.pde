// Jugador: WASD reconfigurable (HashMap), apunta al mouse con PVector.
class Jugador extends Entidad {
  HashMap<String, Character> controles = new HashMap<String, Character>();
  PVector apuntado = new PVector(1, 0);
  boolean enTorre = false;
  int municion = 60, municionMax = 150, sinBalasT = 0;
  ArrayList<Arma> armas = new ArrayList<Arma>();   // armas compradas
  Arma arma;                                       // arma equipada
  int cooldownTorre = 700, ultimoCambioTorre = -10000;   // cooldown para subir/bajar (ms)
  final int DURACION_SALTO = 240;
  final float DISTANCIA_MAXIMA_SALTO = CELDA * 7;
  final float PASO_BUSQUEDA_SALTO = 1.0;
  int inicioSaltoMs = -1, finSaltoMs = -1;
  PVector origenSalto = new PVector();
  PVector destinoSalto = new PVector();

  Jugador(float x, float y) {
    super(x, y, 11, 100, 0, 140);
    velMax = 3.4;
    controles.put("arriba", 'w'); controles.put("abajo", 's');
    controles.put("izquierda", 'a'); controles.put("derecha", 'd');
    controles.put("torre", 'e'); controles.put("tienda", 'q'); controles.put("barrera", 'b');
    controles.put("saltar", ' '); controles.put("alcance", 't');
    armas.add(catalogo.get(0)); equipar(0);
  }

  void equipar(int i) {
    if (i < 0 || i >= armas.size()) return;
    arma = armas.get(i); cooldown = arma.cooldown;
  }

  void reiniciar(float x, float y) {
    pos.set(x, y); vel.mult(0); vida = vidaMax; ultimoAtaque = 0;
    enTorre = false; ultimoCambioTorre = -10000;
    inicioSaltoMs = finSaltoMs = -1;
    origenSalto.set(x, y); destinoSalto.set(x, y);
    municion = 60; sinBalasT = 0;
    armas.clear(); armas.add(catalogo.get(0)); equipar(0);
  }

  // --- Salto sobre barreras ---
  boolean estaSaltando() { return inicioSaltoMs >= 0; }

  // Usa la entrada actual; si no hay teclas pulsadas, conserva la direccion de la velocidad.
  PVector direccionMovimiento() {
    PVector dir = new PVector(
      entrada("derecha") - entrada("izquierda"),
      entrada("abajo") - entrada("arriba")
    );
    if (dir.magSq() > 0) return dir.normalize();
    if (vel.magSq() > 0.04) return vel.copy().normalize();
    return null;
  }

  // Comprueba el circulo completo del jugador contra las barreras, no solamente su centro.
  boolean seSolapaConBarrera(PVector punto) {
    int celdaX = floor(punto.x / (float) CELDA);
    int celdaY = floor(punto.y / (float) CELDA);
    int rango = ceil(radio / CELDA) + 1;

    for (int fy = max(0, celdaY - rango); fy <= min(filas - 1, celdaY + rango); fy++) {
      for (int cx = max(0, celdaX - rango); cx <= min(cols - 1, celdaX + rango); cx++) {
        Barrera b = obtenerBarreraEnCelda(cx, fy);
        if (b == null || !b.solida()) continue;

        float qx = constrain(punto.x, b.minX, b.maxX);
        float qy = constrain(punto.y, b.minY, b.maxY);
        float dx = punto.x - qx;
        float dy = punto.y - qy;
        // Un pequeno margen evita aterrizar rozando el bloque y mejora el salto de regreso.
        float radioSeguro = radio + 1.5;
        if (dx * dx + dy * dy < radioSeguro * radioSeguro) return true;
      }
    }
    return false;
  }

  // Las torres y los limites del mapa siguen siendo obstaculos: el salto solo atraviesa barreras.
  boolean fueraDeZonaDeSalto(PVector punto) {
    if (punto.x < radio || punto.x > width - radio ||
        punto.y < radio + 46 || punto.y > height - radio) return true;
    if (torre != null &&
        PVector.dist(punto, torre.pos) < radio + torre.radio) return true;
    for (Torre t : torres)
      if (PVector.dist(punto, t.pos) < radio + t.radio) return true;
    return false;
  }

  // Busca un punto seguro despues de cruzar barreras en cualquiera de los dos sentidos.
  // Se comprueba desde el punto de partida y cada pixel para no perder colisiones rasantes.
  PVector buscarDestinoSalto(PVector dir) {
    boolean encontroBarrera = seSolapaConBarrera(pos);
    for (float distancia = PASO_BUSQUEDA_SALTO;
         distancia <= DISTANCIA_MAXIMA_SALTO + 0.001;
         distancia += PASO_BUSQUEDA_SALTO) {
      PVector candidato = PVector.add(pos, PVector.mult(dir, distancia));
      if (fueraDeZonaDeSalto(candidato)) break;

      if (seSolapaConBarrera(candidato)) {
        encontroBarrera = true;
      } else if (encontroBarrera) {
        return candidato;
      }
    }
    return null;
  }

  void saltar() {
    if (enTorre || estaSaltando()) return;
    PVector dir = direccionMovimiento();
    if (dir == null) return;

    PVector destino = buscarDestinoSalto(dir);
    if (destino == null) return; // no hay una zona segura dentro del alcance

    origenSalto.set(pos);
    destinoSalto.set(destino);
    inicioSaltoMs = millis();
    finSaltoMs = inicioSaltoMs + DURACION_SALTO;
    vel.mult(0);
    acc.mult(0);
  }

  // Interpolacion suave: el jugador recorre una trayectoria fija y aterriza en el punto validado.
  void actualizarSalto() {
    float progreso = constrain((millis() - inicioSaltoMs) / (float) DURACION_SALTO, 0, 1);
    float suave = progreso * progreso * (3 - 2 * progreso);
    pos.set(
      lerp(origenSalto.x, destinoSalto.x, suave),
      lerp(origenSalto.y, destinoSalto.y, suave)
    );

    if (progreso >= 1) {
      pos.set(destinoSalto);
      inicioSaltoMs = finSaltoMs = -1;
      vel.mult(0);
      acc.mult(0);
    }
  }

  float alturaSalto() {
    if (!estaSaltando()) return 0;
    float progreso = constrain((millis() - inicioSaltoMs) / (float) DURACION_SALTO, 0, 1);
    return sin(progreso * PI) * radio * 1.7;
  }

  // --- Subir y bajar de la torre central ---
  boolean puedeCambiarTorre() { return millis() - ultimoCambioTorre >= cooldownTorre; }
  float cargaTorre() { return constrain((millis() - ultimoCambioTorre) / (float) cooldownTorre, 0, 1); }
  boolean cercaDeTorre() { return torre != null && PVector.dist(pos, torre.pos) < torre.radio + radio + 18; }

  void alternarTorre() {
    if (!puedeCambiarTorre()) return;
    if (enTorre) bajar();
    else if (cercaDeTorre()) subir();
  }

  void subir() {
    enTorre = true; vel.mult(0); acc.mult(0); pos.set(torre.pos);
    ultimoCambioTorre = millis();
  }

  void bajar() {   // sale de la torre hacia donde apunta
    enTorre = false;
    pos.set(PVector.add(torre.pos, PVector.mult(apuntado, torre.radio + radio + 4)));
    ultimoCambioTorre = millis();
  }

  int entrada(String accion) {
    Boolean b = teclas.get(controles.get(accion));
    return (b != null && b) ? 1 : 0;
  }

  void actualizar() {
    if (sinBalasT > 0) sinBalasT--;
    if (!enTorre && !estaSaltando()) {   // durante el salto se respeta la trayectoria calculada
      PVector dir = new PVector(entrada("derecha") - entrada("izquierda"), entrada("abajo") - entrada("arriba"));
      if (dir.magSq() > 0) { dir.normalize().mult(0.75); acc.add(dir); }
    }
    apuntado = PVector.sub(new PVector(mouseX, mouseY), pos);   // vector jugador -> mouse
    if (apuntado.magSq() == 0) apuntado.set(1, 0);
    angulo = apuntado.heading();
    apuntado.normalize();

    if (enTorre) { pos.set(torre.pos); vel.mult(0); acc.mult(0); return; }

    if (estaSaltando()) {
      actualizarSalto();
      if (estaSaltando()) return; // no se aplican empujones de barreras durante el recorrido
    }

    super.actualizar();
    int celdaX = floor(pos.x / (float) CELDA);
    int celdaY = floor(pos.y / (float) CELDA);
    int rango = ceil(radio / CELDA) + 1;
    for (int fy = max(0, celdaY-rango); fy <= min(filas-1, celdaY+rango); fy++)
      for (int cx = max(0, celdaX-rango); cx <= min(cols-1, celdaX+rango); cx++) {
        Barrera b = obtenerBarreraEnCelda(cx, fy);
        if (b != null) b.empujar(this);
      }

    if (torre != null && colision(torre)) separarDe(torre);
    for (Torre t : torres) if (colision(t)) separarDe(t);
    pos.x = constrain(pos.x, radio, width - radio); pos.y = constrain(pos.y, radio + 46, height - radio);   // el borde va ultimo
  }

  void disparar() {
    if (!puedeAtacar()) return;
    ultimoAtaque = millis();
    if (municion <= 0) { sinBalasT = 40; return; }   // sin balas: no dispara
    municion--;
    PVector boca = PVector.add(pos, PVector.mult(apuntado, (radio + arma.largo - 4) * (enTorre ? 1.2 : 1)));
    arma.disparar(boca, apuntado);
    particulas.chispas(boca, angulo);
    vel.sub(PVector.mult(apuntado, arma.retroceso));   // retroceso
    shake += arma.retroceso * 2;
  }

  void mostrar() {
    if (cargaTorre() < 1) {   // indicador del cooldown de subir/bajar
      noFill(); stroke(255, 220, 80, 200); strokeWeight(2);
      arc(pos.x, pos.y, radio*3.4, radio*3.4, -HALF_PI, -HALF_PI + TWO_PI*cargaTorre());
      noStroke(); strokeWeight(1);
    }
    float elevacion = alturaSalto();
    pushMatrix(); translate(pos.x, pos.y);
    noStroke(); fill(0, 70); ellipse(0, 4, radio*2.4 * (1 - elevacion / max(1, radio*3)), radio*1.6);
    translate(0, -elevacion);
    if (enTorre) scale(1.2);   // arriba de la torre se ve mas grande (altura)
    rotate(angulo);
    color c = flash > 0 ? color(255) : color(60, 110, 200);
    fill(arma.c); rect(radio - 5 + arma.largo/2, 0, arma.largo, arma.perdigones > 1 ? 6 : 5);
    // El dibujo custom queda contenido en el extremo del cañon, sin tapar el cuerpo.
    if (arma.trazos != null && arma.largo > 10)
      dibujarTrazos(arma.trazos, radio + 3, -radio*0.32, max(6, arma.largo - 8), radio*0.64, arma.c);
    fill(230, 190, 150); rect(radio*0.8, -radio*0.75, 7, 5); rect(radio + 4, radio*0.5, 7, 5);
    fill(c); rect(0, 0, radio*1.7, radio*2.2);
    fill(lerpColor(c, color(0), 0.4)); rect(-radio*0.4, 0, radio*0.6, radio*1.6);
    fill(90, 70, 45); rect(radio*0.15, 0, radio*1.2, radio*1.2);
    fill(120, 95, 60); rect(radio*0.3, 0, radio*0.6, radio*0.7);
    popMatrix();
  }
}
