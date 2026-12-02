// Cada muestra registra los dos extremos del filo en coordenadas del mundo.
// Al unir muestras consecutivas se forma una cinta continua, no copias del arma.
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
  static final float DISTANCIA_MUESTRA = 3.5;
  static final int VIDA_TRAZADO_MS = 155;
  static final int BANDAS_TRAZADO = 6;

  float alcance, apertura;
  int tipoAtaque, duracionAnimacion;
  int inicioAnimacionMs = -1;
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
    trayectoria.clear();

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

  float largoVisual() {
    if (tipoAtaque == LINEAL) return 25;
    if (tipoAtaque == CIRCULAR) return 36;
    return 31;
  }

  // Dibuja una silueta completa, no una linea terminada en una punta triangular.
  // El golpe usa un baston; las otras dos armas tienen empunadura, guarda y hoja.
  void dibujarFormaArma(float largo, float alfa) {
    pushStyle();
    strokeCap(ROUND);
    strokeJoin(ROUND);

    if (tipoAtaque == CONO) {
      stroke(65, 45, 28, alfa);
      strokeWeight(7);
      line(-10, 0, largo, 0);
      stroke(170, 125, 76, alfa);
      strokeWeight(2);
      line(-8, -1.2, largo - 2, -1.2);
      stroke(90, 58, 34, alfa);
      strokeWeight(1.5);
      line(-5, 1.5, largo - 3, 1.5);
      noStroke();
      fill(75, 52, 34, alfa);
      ellipse(-10, 0, 8, 8);
      fill(190, 150, 95, alfa);
      ellipse(largo - 2, 0, 5, 5);
    } else {
      // Mango oscuro con una franja de cuero y remate metalico.
      stroke(65, 43, 29, alfa);
      strokeWeight(6);
      line(-10, 0, 0, 0);
      stroke(165, 122, 73, alfa);
      strokeWeight(2);
      line(-8, -1.1, -2, -1.1);
      stroke(205, 175, 120, alfa);
      strokeWeight(1.2);
      line(-8, 1.1, -2, 1.1);

      noStroke();
      fill(100, 78, 54, alfa);
      ellipse(-10, 0, 6, 6);

      // Guarda corta y visible para que se lea como un arma empunada.
      stroke(88, 72, 52, alfa);
      strokeWeight(tipoAtaque == LINEAL ? 3 : 3.8);
      line(-1, -5.2, 1.5, 5.2);
      stroke(195, 175, 132, alfa * 0.75);
      strokeWeight(1);
      line(-0.2, -4.2, 1.1, 4.2);

      // Hoja estilizada: cuerpo estrecho, filos y nervio central.
      float ancho = tipoAtaque == LINEAL ? 2.8 : 3.4;
      noStroke();
      fill(lerpColor(c, color(245, 248, 250), 0.62), alfa);
      beginShape();
      vertex(2, -ancho);
      vertex(largo - 5, -ancho * 0.72);
      vertex(largo, 0);
      vertex(largo - 5, ancho * 0.72);
      vertex(2, ancho);
      endShape(CLOSE);

      stroke(255, alfa * 0.72);
      strokeWeight(1);
      line(3, -ancho * 0.55, largo - 6, -ancho * 0.42);
      stroke(90, 105, 112, alfa * 0.55);
      strokeWeight(0.8);
      line(3, 0, largo - 6, 0);
      stroke(115, 125, 125, alfa * 0.6);
      strokeWeight(0.8);
      line(3, ancho * 0.55, largo - 6, ancho * 0.42);
    }

    popStyle();
  }

  PVector interpolar(PVector a, PVector b, float t) {
    return new PVector(lerp(a.x, b.x, t), lerp(a.y, b.y, t));
  }

  // Inserta puntos intermedios segun la distancia recorrida por el filo.
  // Esto evita quiebres cuando el arma gira rapido entre dos frames.
  void actualizarTrayectoria(PVector base, PVector punta, boolean animando, int ahora) {
    if (animando) {
      if (trayectoria.size() == 0) {
        trayectoria.add(new MuestraTrayectoria(base, punta, ahora));
      } else {
        MuestraTrayectoria anterior = trayectoria.get(trayectoria.size() - 1);
        float recorrido = max(
          PVector.dist(anterior.base, base),
          PVector.dist(anterior.punta, punta)
        );

        if (recorrido >= 1.2) {
          int pasos = max(1, ceil(recorrido / DISTANCIA_MUESTRA));
          for (int i = 1; i <= pasos; i++) {
            float t = i / (float) pasos;
            PVector baseIntermedio = interpolar(anterior.base, base, t);
            PVector puntaIntermedia = interpolar(anterior.punta, punta, t);
            int tiempoIntermedio = round(lerp(anterior.tiempo, ahora, t));
            trayectoria.add(new MuestraTrayectoria(
              baseIntermedio, puntaIntermedia, tiempoIntermedio
            ));
          }
        }
      }
    }

    while (trayectoria.size() > 0 &&
           ahora - trayectoria.get(0).tiempo > VIDA_TRAZADO_MS) {
      trayectoria.remove(0);
    }
    while (trayectoria.size() > 96) trayectoria.remove(0);
  }

  PVector aCoordenadasLocales(PVector puntoMundo, PVector centroVisual,
                              float escalaActual, float anguloJugador) {
    return PVector.sub(puntoMundo, centroVisual)
      .rotate(-anguloJugador).div(escalaActual);
  }

  PVector puntoEnFilo(PVector base, PVector punta, float porcentaje) {
    return interpolar(base, punta, porcentaje);
  }

  // Construye una unica cinta curva con quads entre cada par de muestras.
  // La zona cercana a la empunadura es transparente; el filo exterior concentra el brillo.
  void dibujarTrayectoria(Jugador jugador, int ahora) {
    if (trayectoria.size() < 2) return;

    float escalaActual = jugador.enTorre ? 1.2 : 1;
    PVector centroVisual = new PVector(
      jugador.pos.x, jugador.pos.y - jugador.alturaSalto()
    );

    pushStyle();
    noStroke();

    // Cada banda une dos muestras consecutivas: no se dibujan armas antiguas.
    for (int i = 1; i < trayectoria.size(); i++) {
      MuestraTrayectoria anterior = trayectoria.get(i - 1);
      MuestraTrayectoria actual = trayectoria.get(i);

      float edadAnterior = constrain(
        1 - (ahora - anterior.tiempo) / (float) VIDA_TRAZADO_MS, 0, 1
      );
      float edadActual = constrain(
        1 - (ahora - actual.tiempo) / (float) VIDA_TRAZADO_MS, 0, 1
      );
      float intensidad = pow((edadAnterior + edadActual) * 0.5, 2.0);
      if (intensidad < 0.006) continue;

      PVector baseAnterior = aCoordenadasLocales(
        anterior.base, centroVisual, escalaActual, jugador.angulo
      );
      PVector puntaAnterior = aCoordenadasLocales(
        anterior.punta, centroVisual, escalaActual, jugador.angulo
      );
      PVector baseActual = aCoordenadasLocales(
        actual.base, centroVisual, escalaActual, jugador.angulo
      );
      PVector puntaActual = aCoordenadasLocales(
        actual.punta, centroVisual, escalaActual, jugador.angulo
      );

      for (int banda = 0; banda < BANDAS_TRAZADO; banda++) {
        float u0 = banda / (float) BANDAS_TRAZADO;
        float u1 = (banda + 1) / (float) BANDAS_TRAZADO;
        float centroBanda = (u0 + u1) * 0.5;
        float brilloFilo = pow(centroBanda, 1.45);
        float alfa = 92 * intensidad * brilloFilo;
        if (alfa < 1) continue;

        PVector a = puntoEnFilo(baseAnterior, puntaAnterior, u0);
        PVector b = puntoEnFilo(baseAnterior, puntaAnterior, u1);
        PVector c1 = puntoEnFilo(baseActual, puntaActual, u1);
        PVector d = puntoEnFilo(baseActual, puntaActual, u0);

        fill(lerpColor(c, color(245, 250, 255), 0.28), alfa);
        beginShape(QUADS);
        vertex(a.x, a.y);
        vertex(b.x, b.y);
        vertex(c1.x, c1.y);
        vertex(d.x, d.y);
        endShape(CLOSE);
      }
    }

    // Un filo luminoso y continuo recorre la curva; refuerza la direccion del movimiento.
    strokeCap(ROUND);
    for (int i = 1; i < trayectoria.size(); i++) {
      MuestraTrayectoria anterior = trayectoria.get(i - 1);
      MuestraTrayectoria actual = trayectoria.get(i);
      float edad = (ahora - actual.tiempo) / (float) VIDA_TRAZADO_MS;
      float intensidad = pow(constrain(1 - edad, 0, 1), 2.0);
      if (intensidad < 0.015) continue;

      PVector puntaAnterior = aCoordenadasLocales(
        anterior.punta, centroVisual, escalaActual, jugador.angulo
      );
      PVector puntaActual = aCoordenadasLocales(
        actual.punta, centroVisual, escalaActual, jugador.angulo
      );

      stroke(c, 58 * intensidad);
      strokeWeight(5.5 * intensidad);
      line(puntaAnterior.x, puntaAnterior.y, puntaActual.x, puntaActual.y);

      stroke(lerpColor(c, color(255), 0.55), 145 * intensidad);
      strokeWeight(1.35 * intensidad);
      line(puntaAnterior.x, puntaAnterior.y, puntaActual.x, puntaActual.y);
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

    // La referencia angular queda fijada al iniciar el ataque, aunque se mueva el mouse.
    float desfaseAtaque = animando
      ? atan2(sin(anguloAtaque - jugador.angulo), cos(anguloAtaque - jugador.angulo))
      : 0;
    float rotacion = desfaseAtaque;
    float avance = 0;
    float largo = largoVisual();

    if (animando && tipoAtaque == CIRCULAR) {
      // Empieza en guardia, completa los 360 grados y vuelve al mismo angulo.
      rotacion += progreso * TWO_PI;
    } else if (animando && tipoAtaque == CONO) {
      // Preparacion, barrido completo y recuperacion hasta la posicion de guardia.
      float medioArco = apertura * 0.5;
      if (progreso < 0.18) {
        float fase = progreso / 0.18;
        float suave = fase * fase * (3 - 2 * fase);
        rotacion -= medioArco * suave;
      } else if (progreso < 0.82) {
        float fase = (progreso - 0.18) / 0.64;
        float suave = fase * fase * (3 - 2 * fase);
        rotacion = desfaseAtaque + lerp(-medioArco, medioArco, suave);
      } else {
        float fase = (progreso - 0.82) / 0.18;
        float suave = fase * fase * (3 - 2 * fase);
        rotacion = desfaseAtaque + lerp(medioArco, 0, suave);
      }
    } else if (animando && tipoAtaque == LINEAL) {
      // La estocada recorre todo el alcance visual y luego vuelve a guardia.
      float distancia = max(0, alcance - (jugador.radio + 11 + largo - 1));
      float extension;
      if (progreso < 0.43) {
        float fase = progreso / 0.43;
        extension = 1 - pow(1 - fase, 3);
      } else if (progreso < 0.57) {
        extension = 1;
      } else {
        float fase = (progreso - 0.57) / 0.43;
        extension = 1 - fase * fase * (3 - 2 * fase);
      }
      avance = distancia * extension;
    }

    float escala = jugador.enTorre ? 1.2 : 1;
    PVector centroVisual = new PVector(
      jugador.pos.x, jugador.pos.y - jugador.alturaSalto()
    );
    float anguloMundo = jugador.angulo + rotacion;
    float origenX = (jugador.radio + 11 + avance) * escala;
    PVector origenMundo = PVector.add(
      centroVisual,
      PVector.mult(PVector.fromAngle(anguloMundo), origenX)
    );

    // La cinta se toma desde el filo, no desde el mango.
    PVector baseMundo = PVector.add(
      origenMundo,
      PVector.mult(PVector.fromAngle(anguloMundo), 2 * escala)
    );
    PVector puntaMundo = PVector.add(
      origenMundo,
      PVector.mult(PVector.fromAngle(anguloMundo), largo * escala)
    );

    actualizarTrayectoria(baseMundo, puntaMundo, animando, ahora);
    dibujarTrayectoria(jugador, ahora);

    float alfa = animando ? 245 - 25 * sin(progreso * PI) : 245;
    pushMatrix();
    rotate(rotacion);
    translate(avance, 0);
    translate(jugador.radio + 11, 0);
    dibujarFormaArma(largo, alfa);
    popMatrix();
  }
}
