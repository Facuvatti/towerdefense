// Jugador: WASD reconfigurable (HashMap), apunta al mouse con PVector.
class Jugador extends Entidad {
  HashMap<String, Character> controles = new HashMap<String, Character>();
  PVector apuntado = new PVector(1, 0);
  float anguloCuerpo = 0;
  boolean orientacionInicializada = false;
  final float ESCALA_VISUAL = 1.35;
  boolean enTorre = false;
  int municion = 60, municionMax = 150, sinBalasT = 0;
  ArrayList<Arma> armas = new ArrayList<Arma>();   // armas compradas
  Arma arma;                                       // arma equipada
  int cooldownTorre = 700, ultimoCambioTorre = -10000;   // cooldown para subir/bajar (ms)
  final int DURACION_SALTO = 200;
  final int COOLDOWN_SALTO = 200;
  // Alcance de anticipacion: permite iniciar el cruce antes de tocar la barrera.
  final float DISTANCIA_MAXIMA_SALTO = CELDA * 8;
  final float PASO_BUSQUEDA_SALTO = 1.0;
  int inicioSaltoMs = -1, finSaltoMs = -1, ultimoSaltoMs = -10000;
  int duracionActualSaltoMs = DURACION_SALTO;
  boolean saltoConDestino = false;
  PVector origenSalto = new PVector();
  PVector destinoSalto = new PVector();
  PVector direccionSalto = new PVector(1, 0);

  Jugador(float x, float y) {
    super(x, y, 12.5, 100, 0, 140);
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
    anguloCuerpo = 0; orientacionInicializada = false;
    inicioSaltoMs = finSaltoMs = -1;
    ultimoSaltoMs = -10000; duracionActualSaltoMs = DURACION_SALTO;
    saltoConDestino = false;
    origenSalto.set(x, y); destinoSalto.set(x, y);
    direccionSalto.set(1, 0);
    municion = 60; sinBalasT = 0;
    armas.clear(); armas.add(catalogo.get(0)); equipar(0);
  }

  // --- Salto sobre barreras ---
  boolean estaSaltando() { return inicioSaltoMs >= 0; }

  // Prioriza las teclas, luego la velocidad y finalmente hacia donde apunta el jugador.
  // Esto permite saltar incluso estando quieto.
  PVector direccionMovimiento() {
    PVector dir = new PVector(
      entrada("derecha") - entrada("izquierda"),
      entrada("abajo") - entrada("arriba")
    );
    if (dir.magSq() > 0) return dir.normalize();
    if (vel.magSq() > 0.04) return vel.copy().normalize();
    if (apuntado.magSq() > 0.001) return apuntado.copy().normalize();
    return new PVector(1, 0);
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
    if (enTorre || estaSaltando() || millis() - ultimoSaltoMs < COOLDOWN_SALTO) return;

    PVector dir = direccionMovimiento();
    PVector destino = buscarDestinoSalto(dir);

    origenSalto.set(pos);
    direccionSalto.set(dir);
    // Si hay una barrera en el recorrido, se calcula un aterrizaje seguro.
    // Si no la hay, se ejecuta un salto normal y se conserva el movimiento.
    saltoConDestino = destino != null;
    if (saltoConDestino) {
      destinoSalto.set(destino);
      vel.mult(0);
      acc.mult(0);
    } else {
      destinoSalto.set(pos);
    }

    inicioSaltoMs = millis();
    ultimoSaltoMs = inicioSaltoMs;
    duracionActualSaltoMs = DURACION_SALTO;
    finSaltoMs = inicioSaltoMs + duracionActualSaltoMs;
  }

  // Interpolacion suave para el salto que atraviesa una barrera.
  void actualizarSalto() {
    float progreso = constrain(
      (millis() - inicioSaltoMs) / (float) duracionActualSaltoMs, 0, 1
    );
    float suave = progreso * progreso * (3 - 2 * progreso);
    pos.set(
      lerp(origenSalto.x, destinoSalto.x, suave),
      lerp(origenSalto.y, destinoSalto.y, suave)
    );

    if (progreso >= 1) {
      pos.set(destinoSalto);
      inicioSaltoMs = finSaltoMs = -1;
      saltoConDestino = false;
      vel.mult(0);
      acc.mult(0);
    }
  }

  // Anticipa una barrera que esta adelante: no hace falta tocarla ni estar solapado.
  // Si aparece dentro del alcance, convierte el salto libre en un cruce con aterrizaje seguro.
  boolean corregirCruceDuranteSalto() {
    PVector dir = direccionMovimiento();
    PVector salida = buscarDestinoSalto(dir);
    if (salida == null) return false;

    int restante = max(60, finSaltoMs - millis());
    origenSalto.set(pos);
    destinoSalto.set(salida);
    inicioSaltoMs = millis();
    duracionActualSaltoMs = restante;
    finSaltoMs = inicioSaltoMs + restante;
    saltoConDestino = true;
    vel.mult(0);
    acc.mult(0);
    actualizarSalto();
    return true;
  }

  float alturaSalto() {
    if (!estaSaltando()) return 0;
    float progreso = constrain(
      (millis() - inicioSaltoMs) / (float) max(1, duracionActualSaltoMs), 0, 1
    );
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

  // El cuerpo mira principalmente al objetivo, pero acompana la direccion real
  // del desplazamiento con un giro corto y suavizado.
  void actualizarOrientacionCuerpo() {
    if (!orientacionInicializada) {
      anguloCuerpo = angulo;
      orientacionInicializada = true;
      return;
    }

    float velocidad = constrain(vel.mag() / max(0.1, velMax), 0, 1);
    float direccionMovimiento = vel.magSq() > 0.05 ? vel.heading() : angulo;
    float diferencia = atan2(
      sin(direccionMovimiento - angulo),
      cos(direccionMovimiento - angulo)
    );
    float inclinacion = constrain(diferencia, -0.65, 0.65) * 0.38 * velocidad;
    float objetivo = angulo + inclinacion;
    float delta = atan2(
      sin(objetivo - anguloCuerpo),
      cos(objetivo - anguloCuerpo)
    );
    anguloCuerpo += delta * 0.16;
  }

  // Dibuja cada tramo del brazo como un cuadrilatero de esquinas rectas.
  void dibujarSegmentoRectangular(PVector desde, PVector hasta,
                                  float grosor, color tono) {
    PVector direccion = PVector.sub(hasta, desde);
    if (direccion.magSq() < 0.001) return;
    direccion.normalize();
    PVector lateral = new PVector(-direccion.y, direccion.x);
    lateral.mult(grosor * 0.5);

    noStroke();
    fill(tono);
    beginShape(QUADS);
    vertex(desde.x + lateral.x, desde.y + lateral.y);
    vertex(hasta.x + lateral.x, hasta.y + lateral.y);
    vertex(hasta.x - lateral.x, hasta.y - lateral.y);
    vertex(desde.x - lateral.x, desde.y - lateral.y);
    endShape(CLOSE);
  }

  // Brazo articulado con segmentos rectangulares y un guante angular.
  // No usa lineas con extremos redondeados ni articulaciones circulares.
  void dibujarBrazoRectangular(PVector hombro, PVector codo, PVector mano,
                               color colorManga, boolean guante) {
    PVector direccionMano = PVector.sub(mano, codo);
    if (direccionMano.magSq() < 0.001) direccionMano.set(1, 0);
    direccionMano.normalize();

    // Hombro y brazo superior con mas presencia; antebrazo claramente mas estrecho.
    dibujarSegmentoRectangular(hombro, codo, 7.0,
      lerpColor(colorManga, color(0), 0.42));
    dibujarSegmentoRectangular(hombro, codo, 5.2, colorManga);

    // Codo cuadrado, integrado en el cambio de direccion.
    PVector direccionSuperior = PVector.sub(codo, hombro);
    pushMatrix();
    translate(codo.x, codo.y);
    rotate(direccionSuperior.heading());
    noStroke();
    fill(lerpColor(colorManga, color(0), 0.34));
    rect(0, 0, 4.4, 4.4);
    fill(colorManga);
    rect(0, 0, 3.3, 3.3);
    popMatrix();

    // Antebrazo corto y fino, con una muñequera oscura.
    dibujarSegmentoRectangular(codo, mano, 4.3,
      color(49, 43, 43));
    dibujarSegmentoRectangular(codo, mano, 3.0,
      guante ? color(75, 61, 54) : color(204, 158, 124));

    PVector inicioGuante = PVector.sub(mano, PVector.mult(direccionMano, 2.2));
    PVector finGuante = PVector.add(mano, PVector.mult(direccionMano, 1.7));
    dibujarSegmentoRectangular(inicioGuante, finGuante, 4.1,
      guante ? color(38, 42, 52) : color(207, 164, 132));
    dibujarSegmentoRectangular(
      PVector.add(inicioGuante, new PVector(0, -0.45)),
      PVector.add(finGuante, new PVector(0, -0.45)),
      0.65, guante ? color(112, 103, 88) : color(238, 199, 164)
    );
  }

  // Silueta organica vista desde arriba: hombros anchos y cintura compacta.
  void dibujarTorsoProcedural(color tono) {
    pushStyle();
    noStroke();

    fill(lerpColor(tono, color(0), 0.48));
    beginShape();
    vertex(-8, -4);
    bezierVertex(-8, -8, -3.5, -9, 0.5, -8.5);
    bezierVertex(4.5, -9, 8.5, -6.5, 9, -3);
    bezierVertex(10, -1, 10, 1, 9, 3);
    bezierVertex(8.5, 6.5, 4.5, 9, 0.5, 8.5);
    bezierVertex(-3.5, 9, -8, 8, -8, 4);
    bezierVertex(-10, 1.5, -10, -1.5, -8, -4);
    endShape(CLOSE);

    fill(tono);
    beginShape();
    vertex(-7, -3.8);
    bezierVertex(-6.5, -7, -2.8, -7.7, 0.8, -7.4);
    bezierVertex(4.5, -7.7, 7.3, -5.5, 7.7, -2.5);
    bezierVertex(8.7, 0, 8.7, 0, 7.7, 2.5);
    bezierVertex(7.3, 5.5, 4.5, 7.7, 0.8, 7.4);
    bezierVertex(-2.8, 7.7, -6.5, 7, -7, 3.8);
    bezierVertex(-8.5, 1.5, -8.5, -1.5, -7, -3.8);
    endShape(CLOSE);

    // Pechera y panel central: pocos planos grandes para que se lean a escala de juego.
    fill(lerpColor(tono, color(255), 0.22));
    beginShape();
    vertex(-1.5, -5.5);
    bezierVertex(2, -6.8, 5.5, -4.8, 6.2, -2.2);
    vertex(6.2, 2.2);
    bezierVertex(5.5, 4.8, 2, 6.8, -1.5, 5.5);
    bezierVertex(-3.5, 3, -3.5, -3, -1.5, -5.5);
    endShape(CLOSE);

    fill(lerpColor(tono, color(0), 0.32));
    quad(-5.7, -3.5, -2.2, -4.8, -2.2, 4.8, -5.7, 3.5);

    // Cinturon y broche.
    fill(83, 61, 43);
    rect(-4.2, 0, 4.2, 7.5);
    fill(183, 145, 91);
    rect(-3.2, 0, 1.6, 4.2);
    fill(45, 43, 42);
    rect(-6.2, 0, 2.0, 4.5);

    // Hombreras en forma de bloque, unidas al torso y no como piezas flotantes.
    fill(lerpColor(tono, color(255), 0.12));
    rect(2.2, -6.6, 5.6, 3.4);
    rect(2.2, 6.6, 5.6, 3.4);
    fill(lerpColor(tono, color(0), 0.28));
    rect(2.1, -6.6, 1.5, 2.7);
    rect(2.1, 6.6, 1.5, 2.7);

    popStyle();
  }

  // Cabello visible alrededor de la cara: volumen trasero, mechon y dos planos de luz.
  void dibujarCabezaConPelo() {
    pushStyle();
    noStroke();

    // Masa principal de pelo, atras y alrededor de la cabeza.
    fill(48, 30, 25);
    beginShape();
    vertex(-7, -2.5);
    bezierVertex(-10, -6.5, -7.5, -10.5, -3.8, -10.2);
    bezierVertex(-0.5, -12.3, 4.2, -9.8, 6.3, -6.1);
    bezierVertex(8.7, -2.8, 8.1, 3.8, 4.8, 7.2);
    bezierVertex(1.5, 10, -4.1, 9, -7, 4.7);
    bezierVertex(-9.3, 2.7, -9.2, -0.2, -7, -2.5);
    endShape(CLOSE);

    // Cara centrada sobre el torso, sin ojos aislados.
    fill(211, 164, 127);
    ellipse(0.5, 0, 8.8, 9.5);
    fill(232, 190, 151);
    ellipse(1.4, -1.2, 5.2, 5.8);

    // Flequillo barrido hacia el frente y volumen superior.
    fill(57, 34, 27);
    beginShape();
    vertex(-5.8, -5.2);
    bezierVertex(-3.8, -10.1, 1.8, -10.5, 6.1, -6.4);
    bezierVertex(4.2, -5.5, 2.7, -4.1, 0.6, -3.8);
    bezierVertex(-1.5, -3.3, -3.7, -3.7, -5.8, -5.2);
    endShape(CLOSE);

    // Mechon lateral para que la cabeza no se lea como una esfera pelada.
    fill(67, 39, 29);
    beginShape();
    vertex(-6.1, -2.4);
    bezierVertex(-9.2, -0.3, -8.3, 3.7, -5.2, 5.8);
    bezierVertex(-4.8, 3.1, -4.9, 0.2, -6.1, -2.4);
    endShape(CLOSE);

    // Brillos cortos sobre el pelo.
    noFill();
    stroke(133, 83, 51);
    strokeWeight(1.15);
    bezier(-4.5, -7.2, -1.7, -10.0, 1.8, -9.2, 3.4, -7.2);
    stroke(105, 63, 41);
    bezier(-6.2, -1.0, -7.4, 1.0, -6.7, 3.1, -5.3, 4.1);

    // Nariz/sombra frontal muy discreta, sin puntos que parezcan ojos.
    noStroke();
    fill(139, 87, 69);
    quad(4.1, -0.7, 5.5, 0, 4.1, 0.7, 3.6, 0);

    popStyle();
  }

  void dibujarPiernasYBotas(color tono) {
    pushStyle();
    noStroke();

    fill(lerpColor(tono, color(0), 0.58));
    quad(-5.5, -4.6, -1.7, -4.8, -3.0, -9.6, -7.0, -8.5);
    quad(-5.5, 4.6, -1.7, 4.8, -3.0, 9.6, -7.0, 8.5);

    fill(39, 42, 47);
    quad(-7.0, -8.5, -3.0, -9.6, -9.2, -12.0, -11.0, -9.0);
    quad(-7.0, 8.5, -3.0, 9.6, -9.2, 12.0, -11.0, 9.0);

    fill(101, 77, 55);
    quad(-8.1, -9.2, -4.6, -10.2, -8.8, -11.1, -10.1, -9.2);
    quad(-8.1, 9.2, -4.6, 10.2, -8.8, 11.1, -10.1, 9.2);

    popStyle();
  }

  void actualizar() {
    if (sinBalasT > 0) sinBalasT--;
    if (!enTorre && !(estaSaltando() && saltoConDestino)) {
      PVector dir = new PVector(entrada("derecha") - entrada("izquierda"), entrada("abajo") - entrada("arriba"));
      if (dir.magSq() > 0) { dir.normalize().mult(0.75); acc.add(dir); }
    }
    apuntado = PVector.sub(new PVector(mouseX, mouseY), pos);   // vector jugador -> mouse
    if (apuntado.magSq() == 0) apuntado.set(1, 0);
    angulo = apuntado.heading();
    apuntado.normalize();
    actualizarOrientacionCuerpo();

    if (enTorre) { pos.set(torre.pos); vel.mult(0); acc.mult(0); return; }

    if (estaSaltando() && saltoConDestino) {
      actualizarSalto();
      if (estaSaltando()) return;
    } else {
      // En un salto libre se conserva el movimiento normal, como en la version original.
      super.actualizar();

      if (estaSaltando() && !saltoConDestino) {
        if (corregirCruceDuranteSalto()) {
          if (estaSaltando()) return;
        }

        if (estaSaltando() && millis() >= finSaltoMs) {
          inicioSaltoMs = finSaltoMs = -1;
          saltoConDestino = false;
        } else if (estaSaltando()) {
          // Mientras esta en el aire no se aplican empujones de barreras.
          if (torre != null && colision(torre)) separarDe(torre);
          for (Torre t : torres) if (colision(t)) separarDe(t);
          pos.x = constrain(pos.x, radio, width - radio);
          pos.y = constrain(pos.y, radio + 46, height - radio);
          return;
        }
      }
    }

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

  boolean tieneArmaDeFuego() {
    for (Arma a : armas) if (a instanceof ArmaDeFuego) return true;
    return false;
  }

  void atacar() {
    if (!puedeAtacar()) return;
    ultimoAtaque = millis();
    arma.atacar(this);
  }

  void mostrar() {
    pushStyle();
    if (cargaTorre() < 1) {
      noFill(); stroke(255, 220, 80, 200); strokeWeight(2);
      arc(pos.x, pos.y, radio*3.4, radio*3.4, -HALF_PI, -HALF_PI + TWO_PI*cargaTorre());
      noStroke(); strokeWeight(1);
    }

    float elevacion = alturaSalto();
    int ahora = millis();
    ArmaCuerpoACuerpo armaCuerpo = arma instanceof ArmaCuerpoACuerpo
      ? (ArmaCuerpoACuerpo) arma : null;
    float giroAtaque = armaCuerpo != null
      ? armaCuerpo.rotacionCuerpoActual(this, ahora) : 0;

    pushMatrix();
    translate(pos.x, pos.y);
    noStroke();
    fill(0, 70);
    ellipse(0, 4, radio*2.4 * (1 - elevacion / max(1, radio*3)), radio*1.6);
    translate(0, -elevacion);
    scale(ESCALA_VISUAL);  // Escala unica compartida con el arma y su trayectoria.
    if (enTorre) scale(1.2);
    rotate(anguloCuerpo + giroAtaque);
    rectMode(CENTER);

    color cuerpo = flash > 0 ? color(255) : color(60, 110, 200);

    // Piernas, torso y cabeza comparten una silueta compacta.
    dibujarPiernasYBotas(cuerpo);

    if (armaCuerpo != null) {
      armaCuerpo.mostrarBrazoApoyo(this, cuerpo);
    } else {
      dibujarBrazoRectangular(new PVector(3, -5), new PVector(6.5, -8),
        new PVector(10, -4.5), cuerpo, false);
    }

    dibujarTorsoProcedural(cuerpo);
    dibujarCabezaConPelo();

    if (armaCuerpo != null) {
      // El brazo se dibuja por debajo de la empunadura; el arma queda arriba.
      armaCuerpo.mostrarBrazoPrincipal(this, cuerpo);
    } else {
      dibujarBrazoRectangular(new PVector(3, 5), new PVector(7.5, 7.5),
        new PVector(12, 3.5), cuerpo, false);
    }

    arma.mostrar(this);
    popMatrix();
    popStyle();
  }
}
