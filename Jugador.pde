// Jugador: WASD reconfigurable (HashMap), apunta al mouse con PVector.
class Jugador extends Entidad {
  HashMap<String, Character> controles = new HashMap<String, Character>();
  PVector apuntado = new PVector(1, 0);
  float anguloCuerpo = 0;
  boolean orientacionInicializada = false;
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

    // Mangas y antebrazos mas finos para que la empunadura no se pierda.
    dibujarSegmentoRectangular(hombro, codo, 5.6,
      lerpColor(colorManga, color(0), 0.42));
    dibujarSegmentoRectangular(hombro, codo, 4.0, colorManga);

    // La articulacion es una pieza cuadrada, no una union redondeada.
    PVector direccionSuperior = PVector.sub(codo, hombro);
    pushMatrix();
    translate(codo.x, codo.y);
    rotate(direccionSuperior.heading());
    noStroke();
    fill(lerpColor(colorManga, color(0), 0.34));
    rect(0, 0, 4.8, 4.8);
    fill(colorManga);
    rect(0, 0, 3.6, 3.6);
    popMatrix();

    dibujarSegmentoRectangular(codo, mano, 4.9,
      color(70, 55, 48));
    dibujarSegmentoRectangular(codo, mano, 3.5,
      guante ? color(91, 69, 54) : color(204, 158, 124));

    // El guante es compacto y queda justo debajo del mango del arma.
    PVector inicioGuante = PVector.sub(mano, PVector.mult(direccionMano, 2.4));
    PVector finGuante = PVector.add(mano, PVector.mult(direccionMano, 1.8));
    dibujarSegmentoRectangular(inicioGuante, finGuante, 4.6,
      guante ? color(46, 48, 58) : color(207, 164, 132));
    dibujarSegmentoRectangular(
      PVector.add(inicioGuante, new PVector(0, -0.5)),
      PVector.add(finGuante, new PVector(0, -0.5)),
      0.7, guante ? color(112, 103, 88) : color(238, 199, 164)
    );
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
    scale(1.35);  // Mayor presencia visual sin alterar las proporciones del personaje.
    if (enTorre) scale(1.2);
    rotate(anguloCuerpo + giroAtaque);
    rectMode(CENTER);

    color cuerpo = flash > 0 ? color(255) : color(60, 110, 200);

    // Botas y silueta trasera: el personaje ahora tiene volumen y direccion clara.
    noStroke();
    fill(lerpColor(cuerpo, color(0), 0.58));
    rect(-5, -4.5, 8, 5);
    rect(-5, 4.5, 8, 5);
    fill(35, 39, 45);
    rect(-8, -4.5, 5, 4);
    rect(-8, 4.5, 5, 4);

    if (armaCuerpo != null) {
      armaCuerpo.mostrarBrazoApoyo(this, cuerpo);
    } else {
      dibujarBrazoRectangular(new PVector(2, -6), new PVector(8, -10),
        new PVector(17, -5), cuerpo, false);
    }

    // Torso con hombros anchos, cintura compacta y placas de equipo.
    fill(lerpColor(cuerpo, color(0), 0.35));
    beginShape();
    vertex(-8, -5);
    vertex(-5, -8);
    vertex(3, -8);
    vertex(8, -4.5);
    vertex(8, 4.5);
    vertex(3, 8);
    vertex(-5, 8);
    vertex(-8, 5);
    endShape(CLOSE);

    fill(cuerpo);
    beginShape();
    vertex(-6, -4.5);
    vertex(-3.5, -6.5);
    vertex(3, -6.5);
    vertex(6.2, -3.5);
    vertex(6.2, 3.5);
    vertex(3, 6.5);
    vertex(-3.5, 6.5);
    vertex(-6, 4.5);
    endShape(CLOSE);

    fill(lerpColor(cuerpo, color(255), 0.23));
    quad(-2, -5, 4, -3.5, 4, 3.5, -2, 5);
    fill(90, 70, 45);
    rect(-3.5, 0, 3.5, 7);
    fill(145, 113, 75);
    rect(-1.5, 0, 1.3, 5);

    // Cabeza centrada sobre el torso: cuello corto, capucha y visor simple.
    // Se elimina el par de ojos que se confundia con detalles sueltos.
    fill(58, 45, 39);
    rect(0.5, 0, 5.2, 5.8);
    fill(42, 46, 55);
    ellipse(0.5, 0, 11.2, 11.8);
    fill(224, 183, 148);
    ellipse(0.5, 0, 9.1, 9.8);
    fill(47, 52, 62);
    rect(3.5, 0, 2.0, 5.8);
    fill(150, 165, 176);
    rect(2.7, 0, 0.8, 4.4);

    // Hombreras rectangulares que conectan visualmente brazos y torso.
    fill(lerpColor(cuerpo, color(255), 0.16));
    rect(2, -7.1, 6, 4.2);
    rect(2, 7.1, 6, 4.2);
    fill(lerpColor(cuerpo, color(0), 0.28));
    rect(2, -7.1, 2.0, 3.0);
    rect(2, 7.1, 2.0, 3.0);

    if (armaCuerpo != null) {
      // La mano y el brazo quedan debajo del arma; el arma se dibuja al final.
      armaCuerpo.mostrarBrazoPrincipal(this, cuerpo);
    } else {
      dibujarBrazoRectangular(new PVector(2, 6), new PVector(9, 10),
        new PVector(18, 6), cuerpo, false);
    }

    arma.mostrar(this);
    popMatrix();
    popStyle();
  }
}
