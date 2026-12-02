// Una muestra guarda la posicion real de la hoja para reconstruir su estela.
class MuestraTrayectoria {
  PVector base, punta;
  int tiempo;

  MuestraTrayectoria(PVector base, PVector punta, int tiempo) {
    this.base = base.copy();
    this.punta = punta.copy();
    this.tiempo = tiempo;
  }
}

// ArmaCuerpoACuerpo resuelve ataques por cono, barrido circular o estocada lineal.
class ArmaCuerpoACuerpo extends Arma {
  static final int CONO = 0;
  static final int CIRCULAR = 1;
  static final int LINEAL = 2;
  static final int VIDA_TRAZADO_MS = 155;

  float alcance, apertura;
  int tipoAtaque, duracionAnimacion;
  int inicioAnimacionMs = -1;
  int ultimaMuestraMs = -1;
  float anguloAtaque = 0;
  ArrayList<MuestraTrayectoria> trayectoria = new ArrayList<MuestraTrayectoria>();

  ArmaCuerpoACuerpo(String nombre, int precio, int dano, int cooldown,
                    float alcance, float apertura, int tipoAtaque,
                    int duracionAnimacion, color c) {
    super(nombre, precio, dano, cooldown, c);
    this.alcance = alcance;
    this.apertura = apertura;
    this.tipoAtaque = tipoAtaque;
    this.duracionAnimacion = duracionAnimacion;
  }

  void atacar(Jugador jugador) {
    anguloAtaque = jugador.angulo;
    inicioAnimacionMs = millis();

    PVector direccion = jugador.apuntado.copy();
    if (direccion.magSq() < 0.0001) direccion.set(1, 0);
    direccion.normalize();

    for (Zombie zombie : zombies) {
      if (zombie.murio() || !alcanzaObjetivo(jugador, zombie, direccion)) continue;
      zombie.herir(dano);
      particulas.sangre(zombie.pos, 6);

      PVector empuje = PVector.sub(zombie.pos, jugador.pos);
      if (empuje.magSq() > 0.001) {
        empuje.normalize().mult(tipoAtaque == CIRCULAR ? 1.6 : 0.8);
        zombie.vel.add(empuje);
      }
    }
  }

  boolean alcanzaObjetivo(Jugador jugador, Zombie zombie, PVector direccion) {
    PVector haciaZombie = PVector.sub(zombie.pos, jugador.pos);
    float distancia = haciaZombie.mag();

    if (tipoAtaque == CIRCULAR)
      return distancia <= alcance + zombie.radio;

    if (tipoAtaque == LINEAL) {
      // Estocada sin apertura angular: solo importa la distancia a la linea central.
      float proyeccion = haciaZombie.dot(direccion);
      if (proyeccion < -zombie.radio || proyeccion > alcance + zombie.radio) return false;
      PVector puntoLinea = PVector.mult(direccion, constrain(proyeccion, 0, alcance));
      return PVector.dist(haciaZombie, puntoLinea) <= zombie.radio + 2.5;
    }

    if (distancia > alcance + zombie.radio) return false;
    if (distancia < 0.001) return true;
    float anguloObjetivo = haciaZombie.heading();
    float diferencia = atan2(sin(anguloObjetivo - anguloAtaque), cos(anguloObjetivo - anguloAtaque));
    return abs(diferencia) <= apertura * 0.5;
  }

  String detalle() {
    String tipo = tipoAtaque == CIRCULAR ? "360 grados"
      : (tipoAtaque == LINEAL ? "estocada recta" : round(degrees(apertura)) + " grados");
    return "Dano " + dano + "  |  alcance " + round(alcance) + "  |  " + tipo
      + "  |  " + round(60000.0 / cooldown) + " golpes/min";
  }

  void actualizarTrayectoria(PVector base, PVector punta, boolean animando, int ahora) {
    if (animando && (ultimaMuestraMs < 0 || ahora - ultimaMuestraMs >= 12)) {
      trayectoria.add(new MuestraTrayectoria(base, punta, ahora));
      ultimaMuestraMs = ahora;
    }

    while (trayectoria.size() > 0 &&
           ahora - trayectoria.get(0).tiempo > VIDA_TRAZADO_MS) {
      trayectoria.remove(0);
    }
    while (trayectoria.size() > 16) trayectoria.remove(0);
  }

  // Las muestras estan en coordenadas del mundo para que la estela no se pegue al jugador.
  // Se convierten al espacio local actual antes de dibujarlas.
  void dibujarTrayectoria(Jugador jugador, int ahora) {
    if (trayectoria.size() == 0) return;

    pushStyle();
    noFill();
    float escalaVisual = jugador.enTorre ? 1.2 : 1;
    PVector centroVisual = new PVector(jugador.pos.x, jugador.pos.y - jugador.alturaSalto());
    PVector puntaAnterior = null;

    for (MuestraTrayectoria muestra : trayectoria) {
      float antiguedad = ahora - muestra.tiempo;
      float intensidad = constrain(1 - antiguedad / (float) VIDA_TRAZADO_MS, 0, 1);
      float alfa = 105 * intensidad;

      PVector baseLocal = PVector.sub(muestra.base, centroVisual)
        .rotate(-jugador.angulo).div(escalaVisual);
      PVector puntaLocal = PVector.sub(muestra.punta, centroVisual)
        .rotate(-jugador.angulo).div(escalaVisual);

      if (puntaAnterior != null) {
        stroke(c, alfa * 0.75);
        strokeWeight(1.2 + intensidad * 2.0);
        line(puntaAnterior.x, puntaAnterior.y, puntaLocal.x, puntaLocal.y);
      }

      // Siluetas cada vez mas tenues reconstruyen el recorrido de la hoja.
      stroke(c, alfa * 0.55);
      strokeWeight(1 + intensidad * 3.0);
      line(baseLocal.x, baseLocal.y, puntaLocal.x, puntaLocal.y);
      puntaAnterior = puntaLocal;
    }

    popStyle();
  }

  void mostrar(Jugador jugador) {
    int ahora = millis();
    boolean animando = inicioAnimacionMs >= 0 &&
      ahora - inicioAnimacionMs < duracionAnimacion;
    float progreso = animando
      ? constrain((ahora - inicioAnimacionMs) / (float) duracionAnimacion, 0, 1)
      : 1;
    float suave = progreso * progreso * (3 - 2 * progreso);

    // Conserva la direccion del golpe aunque el jugador mueva el cursor durante la animacion.
    float desfaseAtaque = animando
      ? atan2(sin(anguloAtaque - jugador.angulo), cos(anguloAtaque - jugador.angulo))
      : 0;
    float rotacion = desfaseAtaque;
    float avance = 0;

    if (animando && tipoAtaque == CIRCULAR) {
      // La espada completa el barrido alrededor del jugador.
      rotacion += -PI + suave * TWO_PI;
    } else if (animando && tipoAtaque == CONO) {
      // El golpe recorre el cono de un extremo al otro.
      rotacion += lerp(-apertura * 0.5, apertura * 0.5, suave);
    } else if (animando && tipoAtaque == LINEAL) {
      // El cuchillo acompana la estocada: avanza y vuelve a la posicion de reposo.
      avance = sin(progreso * PI) * 24;
    }

    // La hoja del cuchillo es deliberadamente mas corta que la de la espada.
    float largoHoja = tipoAtaque == LINEAL ? 25
      : (tipoAtaque == CIRCULAR ? 42 : 34);
    float grosorHoja = tipoAtaque == LINEAL ? 2.8 : 3.8;
    float baseX = jugador.radio + 11 + avance;
    float puntaX = baseX + largoHoja;
    float anguloMundo = jugador.angulo + rotacion;
    PVector direccionVisual = PVector.fromAngle(anguloMundo);
    float escalaVisual = jugador.enTorre ? 1.2 : 1;
    PVector centroVisual = new PVector(jugador.pos.x, jugador.pos.y - jugador.alturaSalto());
    PVector baseMundo = PVector.add(centroVisual,
      PVector.mult(direccionVisual, baseX * escalaVisual));
    PVector puntaMundo = PVector.add(centroVisual,
      PVector.mult(direccionVisual, (puntaX + 4) * escalaVisual));

    actualizarTrayectoria(baseMundo, puntaMundo, animando, ahora);
    dibujarTrayectoria(jugador, ahora);

    pushStyle();
    if (animando && tipoAtaque == CONO) {
      // El arco permanece orientado hacia el punto al que se inicio el ataque.
      pushMatrix();
      rotate(desfaseAtaque);
      noFill();
      stroke(c, 105 * (1 - progreso));
      strokeWeight(2);
      arc(0, 0, alcance * 2, alcance * 2, -apertura * 0.5, apertura * 0.5);
      popMatrix();
    }

    float alfa = animando ? 235 - progreso * 45 : 235;
    pushMatrix();
    rotate(rotacion);
    translate(avance, 0);

    // Empunadura y hoja separadas para que el movimiento sea legible.
    stroke(90, 65, 42, alfa);
    strokeWeight(5);
    line(jugador.radio + 2, 0, jugador.radio + 11, 0);
    stroke(55, 42, 30, alfa);
    strokeWeight(1.5);
    line(jugador.radio + 4, -1.5, jugador.radio + 9, -1.5);

    stroke(c, alfa);
    strokeWeight(grosorHoja);
    line(jugador.radio + 11, 0, jugador.radio + 11 + largoHoja, 0);
    stroke(c, alfa * 0.75);
    strokeWeight(1);
    line(jugador.radio + 12, -1, jugador.radio + 10 + largoHoja, -1);

    noStroke();
    fill(c, alfa);
    triangle(
      puntaX + 4, 0,
      puntaX - 2, -grosorHoja,
      puntaX - 2, grosorHoja
    );
    popMatrix();
    popStyle();
  }
}
