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

// Evento generado por el arma al contactar un objetivo.
// El impulso se calcula desde la geometria y el punto de contacto del arma.
class ImpactoArma {
  PVector puntoContacto;
  PVector impulso;
  int dano;
  String armaNombre;

  ImpactoArma(PVector puntoContacto, PVector impulso, int dano, String armaNombre) {
    this.puntoContacto = puntoContacto.copy();
    this.impulso = impulso.copy();
    this.dano = dano;
    this.armaNombre = armaNombre;
  }
}

// ArmaCuerpoACuerpo resuelve ataques por cono, barrido circular o estocada lineal.
class ArmaCuerpoACuerpo extends Arma {
  static final int CONO = 0;
  static final int CIRCULAR = 1;
  static final int LINEAL = 2;
  static final int CUCHILLO_IZQUIERDA_DERECHA = 0;
  static final int CUCHILLO_DERECHA_IZQUIERDA = 1;
  static final int CUCHILLO_ESTOCADA = 2;
  static final float DISTANCIA_MUESTRA = 1.6;
  static final int VIDA_TRAZADO_MS = 190;
  static final int BANDAS_TRAZADO = 6;

  float alcance, apertura;
  int tipoAtaque, duracionAnimacion;
  int inicioAnimacionMs = -1;
  float anguloAtaque = 0;
  int faseCuchilloSiguiente = CUCHILLO_IZQUIERDA_DERECHA;
  int faseCuchilloActual = CUCHILLO_IZQUIERDA_DERECHA;
  boolean corteActual = false;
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
    if (tipoAtaque == LINEAL) {
      faseCuchilloActual = faseCuchilloSiguiente;
      faseCuchilloSiguiente++;
      if (faseCuchilloSiguiente > CUCHILLO_ESTOCADA)
        faseCuchilloSiguiente = CUCHILLO_IZQUIERDA_DERECHA;
      corteActual = faseCuchilloActual != CUCHILLO_ESTOCADA;
    } else {
      corteActual = false;
    }
    trayectoria.clear();

    PVector direccion = jugador.apuntado.copy();
    if (direccion.magSq() < 0.0001) direccion.set(1, 0);
    direccion.normalize();

    for (Zombie zombie : zombies) {
      if (zombie.murio() || !alcanzaObjetivo(jugador, zombie, direccion)) continue;

      // El arma genera el impacto; la entidad receptora aplica dano e impulso.
      ImpactoArma impacto = crearImpacto(jugador, zombie, direccion);
      zombie.recibirImpactoArma(impacto);
      particulas.sangre(impacto.puntoContacto, 6);
    }
  }

  // Comprueba el area barrida por el filo lateral completo, no un cono frente al jugador.
  boolean alcanzaCorteCuchillo(Jugador jugador, Zombie zombie) {
    float giroHoja = faseCuchilloActual == CUCHILLO_IZQUIERDA_DERECHA
      ? -HALF_PI : HALF_PI;
    float anguloHoja = anguloAtaque + giroHoja;
    PVector ejeFilo = PVector.fromAngle(anguloHoja);
    PVector ejeBarrido = PVector.fromAngle(anguloHoja + HALF_PI);

    PVector puntoAgarre = PVector.add(
      jugador.pos,
      PVector.mult(PVector.fromAngle(anguloAtaque), jugador.radio)
    );
    PVector haciaObjetivo = PVector.sub(zombie.pos, puntoAgarre);
    float posicionEnFilo = haciaObjetivo.dot(ejeFilo);
    float posicionEnBarrido = haciaObjetivo.dot(ejeBarrido);
    float margen = zombie.radio + 2.5;

    // La hoja ocupa desde su talon hasta la punta; el barrido recorre 8 unidades.
    boolean sobreTodoElFilo = posicionEnFilo >= 4.0 - margen
      && posicionEnFilo <= largoVisual() + 3.0 + margen;
    boolean dentroDelBarrido = posicionEnBarrido >= -margen
      && posicionEnBarrido <= 8.0 + margen;
    return sobreTodoElFilo && dentroDelBarrido;
  }

  boolean alcanzaObjetivo(Jugador jugador, Zombie zombie, PVector direccion) {
    PVector haciaZombie = PVector.sub(zombie.pos, jugador.pos);
    float distancia = haciaZombie.mag();

    if (tipoAtaque == CIRCULAR)
      return distancia <= alcance + zombie.radio;

    if (tipoAtaque == LINEAL) {
      if (corteActual) return alcanzaCorteCuchillo(jugador, zombie);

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

  // Calcula el punto de contacto sobre la hoja y empuja desde ese punto hacia el objetivo.
  // En el barrido circular, la hoja se considera orientada radialmente hacia cada objetivo.
  ImpactoArma crearImpacto(Jugador jugador, Zombie zombie, PVector direccionAtaque) {
    PVector direccionHoja = direccionAtaque.copy();
    if (direccionHoja.magSq() < 0.0001) direccionHoja.set(1, 0);
    direccionHoja.normalize();

    PVector puntoContacto;

    if (tipoAtaque == CIRCULAR || (tipoAtaque == LINEAL && corteActual)) {
      // El barrido y el corte frontal contactan desde el radio del objetivo.
      PVector radial = PVector.sub(zombie.pos, jugador.pos);
      float distancia = radial.mag();
      if (radial.magSq() > 0.0001) direccionHoja = radial.normalize();

      float radioContacto = max(
        jugador.radio + 8,
        distancia - zombie.radio * 0.35
      );
      puntoContacto = PVector.add(
        jugador.pos,
        PVector.mult(direccionHoja, radioContacto)
      );
    } else {
      // Para estocadas y golpes, el contacto se proyecta sobre el eje del arma.
      PVector inicioHoja = PVector.add(
        jugador.pos,
        PVector.mult(direccionHoja, jugador.radio + 8)
      );
      PVector haciaObjetivo = PVector.sub(zombie.pos, inicioHoja);
      float recorridoSobreHoja = constrain(
        haciaObjetivo.dot(direccionHoja), 0, largoVisual()
      );
      puntoContacto = PVector.add(
        inicioHoja,
        PVector.mult(direccionHoja, recorridoSobreHoja)
      );
    }

    // La fuerza nace del punto de contacto hacia el centro del objetivo.
    PVector direccionEmpuje = PVector.sub(zombie.pos, puntoContacto);
    if (direccionEmpuje.magSq() < 0.0001) {
      direccionEmpuje.set(direccionHoja);
    } else {
      direccionEmpuje.normalize();
    }

    // Impulsos en pixeles por frame, aplicados por separado de la velocidad de IA.
    float fuerza = tipoAtaque == CIRCULAR ? 2.4
      : (tipoAtaque == LINEAL ? 6.2 : 5.7);
    PVector impulso = PVector.mult(direccionEmpuje, fuerza);
    return new ImpactoArma(puntoContacto, impulso, dano, nombre);
  }

  String detalle() {
    String tipo = tipoAtaque == CIRCULAR ? "360 grados"
      : (tipoAtaque == LINEAL ? "estocada recta" : round(degrees(apertura)) + " grados");
    return "Dano " + dano + "  |  alcance " + round(alcance) + "  |  " + tipo
      + "  |  " + round(60000.0 / cooldown) + " golpes/min";
  }

  float largoVisual() {
    if (tipoAtaque == LINEAL) return 12;
    if (tipoAtaque == CIRCULAR) return 36;
    return 31;
  }

  // El cuchillo tiene empunadura y hoja cortas; la espada conserva una hoja larga.
  void dibujarFormaArma(float largo, float alfa) {
    if (tipoAtaque == CONO) return;
    boolean cuchillo = tipoAtaque == LINEAL;
    pushStyle();
    strokeCap(ROUND);
    strokeJoin(ROUND);

    if (cuchillo) {
      // Mango compacto, pensado para una hoja corta.
      stroke(65, 43, 29, alfa);
      strokeWeight(4.5);
      line(-6, 0, 0, 0);
      stroke(165, 122, 73, alfa);
      strokeWeight(1.25);
      line(-4.8, -0.8, -1.2, -0.8);
      stroke(205, 175, 120, alfa);
      line(-4.8, 0.8, -1.2, 0.8);
      noStroke();
      fill(100, 78, 54, alfa);
      ellipse(-6, 0, 3.6, 3.6);

      // Guarda minima y hoja corta de punta aguda, no una espada reducida.
      stroke(88, 72, 52, alfa);
      strokeWeight(2.4);
      line(-0.4, -2.4, 0.9, 2.4);
      stroke(195, 175, 132, alfa * 0.7);
      strokeWeight(0.8);
      line(0, -1.8, 0.7, 1.8);

      noStroke();
      fill(lerpColor(c, color(245, 248, 250), 0.68), alfa);
      beginShape();
      vertex(1.2, -1.6);
      vertex(largo - 3.5, -1.1);
      vertex(largo, 0);
      vertex(largo - 3.5, 1.45);
      vertex(1.2, 1.6);
      endShape(CLOSE);

      stroke(255, alfa * 0.72);
      strokeWeight(0.7);
      line(1.7, -1.0, largo - 3.5, -0.75);
      stroke(90, 105, 112, alfa * 0.5);
      strokeWeight(0.6);
      line(1.7, 1.0, largo - 3.5, 0.75);
    } else {
      // Empunadura larga y guarda completa de la espada.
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

      stroke(88, 72, 52, alfa);
      strokeWeight(3.8);
      line(-1, -5.2, 1.5, 5.2);
      stroke(195, 175, 132, alfa * 0.75);
      strokeWeight(1);
      line(-0.2, -4.2, 1.1, 4.2);

      float ancho = 3.4;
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

  boolean animacionActiva(int ahora) {
    return inicioAnimacionMs >= 0 && ahora - inicioAnimacionMs < duracionAnimacion;
  }

  float progresoActual(int ahora) {
    if (!animacionActiva(ahora)) return 1;
    return constrain((ahora - inicioAnimacionMs) / (float) duracionAnimacion, 0, 1);
  }

  float desfaseActual(Jugador jugador, int ahora) {
    // La espada queda unida al cuerpo durante el giro completo; conserva su orientacion inicial relativa.
    if (animacionActiva(ahora) && tipoAtaque == CIRCULAR) {
      float diferenciaInicial = anguloAtaque - jugador.anguloCuerpo;
      return atan2(sin(diferenciaInicial), cos(diferenciaInicial));
    }

    // Fuera de un ataque sigue el cursor; durante el ataque conserva el angulo inicial.
    float objetivo = animacionActiva(ahora) ? anguloAtaque : jugador.angulo;
    float diferencia = objetivo - jugador.anguloCuerpo;
    if (animacionActiva(ahora)) diferencia -= rotacionCuerpoActual(jugador, ahora);
    return atan2(sin(diferencia), cos(diferencia));
  }

  // El torso acompana el recorrido sin hacer un giro rigido completo.
  // El 360 transfiere suavemente el peso; el golpe de puños alterna el eje.
  float rotacionCuerpoActual(Jugador jugador, int ahora) {
    if (!animacionActiva(ahora)) return 0;
    float progreso = progresoActual(ahora);

    if (tipoAtaque == CIRCULAR) return progreso * TWO_PI;
    if (tipoAtaque == CONO) return sin(progreso * TWO_PI) * 0.28;
    return -sin(progreso * PI) * 0.11;
  }

  float rotacionActual(Jugador jugador, int ahora) {
    float base = desfaseActual(jugador, ahora);
    if (!animacionActiva(ahora)) return base;

    // El cuerpo y el arma de la espada giran como una sola pieza.
    if (tipoAtaque == CIRCULAR) return base;

    // Los dos cortes del cuchillo mantienen la hoja horizontal: el barrido es lateral.
    if (tipoAtaque == LINEAL && corteActual) return base;

    // En el golpe no hay arma separada: el movimiento vive en ambos puños.
    return base;
  }

  float suavizado(float t) {
    t = constrain(t, 0, 1);
    return t * t * (3 - 2 * t);
  }

  // Primero se orienta el cuchillo de costado y se mantiene horizontal durante el tajo.
  // El primer filo apunta a la derecha; el segundo, a la izquierda.
  float rotacionHojaCuchilloActual(int ahora) {
    if (!animacionActiva(ahora) || tipoAtaque != LINEAL || !corteActual) return 0;

    float progreso = progresoActual(ahora);
    float lado = faseCuchilloActual == CUCHILLO_IZQUIERDA_DERECHA ? -1 : 1;

    if (progreso < 0.18)
      return lado * HALF_PI * suavizado(progreso / 0.18);
    if (progreso < 0.88) return lado * HALF_PI;
    return lado * HALF_PI * (1 - suavizado((progreso - 0.88) / 0.12));
  }

  // Una vez orientada la hoja, el mango se traslada perpendicularmente a su eje.
  // Asi el filo lateral completo atraviesa el objetivo: primer corte izquierda -> derecha,
  // segundo derecha -> izquierda. El retorno es suave y no empuja el cuchillo hacia su punta.
  PVector desplazamientoCorteCuchilloActual(int ahora) {
    PVector desplazamiento = new PVector();
    if (!animacionActiva(ahora) || tipoAtaque != LINEAL || !corteActual)
      return desplazamiento;

    float progreso = progresoActual(ahora);
    if (progreso < 0.20 || progreso >= 0.88) return desplazamiento;

    float recorrido = constrain((progreso - 0.20) / 0.68, 0, 1);
    float suavidadRecorrido = sin(PI * suavizado(recorrido));
    float distanciaCorte = 8.0 * suavidadRecorrido;

    // El desplazamiento se calcula a 90 grados de la hoja ya girada.
    // Al invertir la orientacion de la hoja tambien se invierte el sentido del barrido.
    float anguloHojaLocal = rotacionHojaCuchilloActual(ahora);
    PVector direccionDeCorte = PVector.fromAngle(anguloHojaLocal + HALF_PI);
    direccionDeCorte.mult(distanciaCorte);
    return direccionDeCorte;
  }



  float avanceActual(Jugador jugador, int ahora) {
    if (!animacionActiva(ahora) || tipoAtaque != LINEAL) return 0;

    float progreso = progresoActual(ahora);
    if (corteActual) return 0;

    // La estocada extiende el arma en linea recta; los tajos solo rotan la hoja.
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
    return 7.5 * extension;
  }

  float pulsoPuño(float progreso, float centro, float ancho) {
    float fuerza = constrain(1 - abs(progreso - centro) / ancho, 0, 1);
    return fuerza * fuerza * (3 - 2 * fuerza);
  }

  // Brazo izquierdo de apoyo, corto y recogido; en boxeo lanza el segundo punio.
  void mostrarBrazoApoyo(Jugador jugador, color colorManga) {
    int ahora = millis();
    float progreso = progresoActual(ahora);
    PVector hombro = new PVector(3.5, -5.1);
    PVector codo;
    PVector mano;

    if (tipoAtaque == CONO) {
      float pulso = animacionActiva(ahora) ? pulsoPuño(progreso, 0.72, 0.25) : 0;
      codo = new PVector(7.3 + pulso * 1.5, -7.2 - pulso * 0.5);
      mano = new PVector(10.0 + pulso * 4.2, -4.0 - pulso * 0.4);
    } else {
      float giro = rotacionActual(jugador, ahora) * -0.12;
      codo = new PVector(7.0, -7.2);
      mano = new PVector(9.5, -4.5);
      codo.rotate(giro);
      mano.rotate(giro);
    }

    jugador.dibujarBrazoRectangular(hombro, codo, mano, colorManga, true);
  }

  // La mano derecha sostiene el cuchillo. Solo acompania el desplazamiento corto del tajo;
  // el brazo no gira: es la hoja la que cambia de orientacion en la empunadura.
  void mostrarBrazoPrincipal(Jugador jugador, color colorManga) {
    int ahora = millis();
    PVector hombro = new PVector(3.5, 5.1);
    PVector codo;
    PVector mano;

    if (tipoAtaque == CONO) {
      float progreso = progresoActual(ahora);
      float pulso = animacionActiva(ahora) ? pulsoPuño(progreso, 0.27, 0.25) : 0;
      codo = new PVector(7.3 + pulso * 1.5, 7.2 + pulso * 0.5);
      mano = new PVector(10.0 + pulso * 4.2, 4.0 + pulso * 0.4);
    } else {
      float rotacion = rotacionActual(jugador, ahora);
      float avance = avanceActual(jugador, ahora);
      PVector desplazamiento = desplazamientoCorteCuchilloActual(ahora);

      mano = new PVector(jugador.radio + avance, 0);
      mano.add(desplazamiento);
      mano.rotate(rotacion);

      codo = new PVector(7.7, 1.4);
      codo.add(PVector.mult(desplazamiento, 0.30));
      codo.rotate(rotacion * 0.42);
    }

    jugador.dibujarBrazoRectangular(hombro, codo, mano, colorManga, true);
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

    float escalaActual = jugador.ESCALA_VISUAL * (jugador.enTorre ? 1.2 : 1);
    PVector centroVisual = new PVector(
      jugador.pos.x, jugador.pos.y - jugador.alturaSalto()
    );
    float orientacionActual = jugador.anguloCuerpo
      + rotacionCuerpoActual(jugador, ahora);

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
        anterior.base, centroVisual, escalaActual, orientacionActual
      );
      PVector puntaAnterior = aCoordenadasLocales(
        anterior.punta, centroVisual, escalaActual, orientacionActual
      );
      PVector baseActual = aCoordenadasLocales(
        actual.base, centroVisual, escalaActual, orientacionActual
      );
      PVector puntaActual = aCoordenadasLocales(
        actual.punta, centroVisual, escalaActual, orientacionActual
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
        anterior.punta, centroVisual, escalaActual, orientacionActual
      );
      PVector puntaActual = aCoordenadasLocales(
        actual.punta, centroVisual, escalaActual, orientacionActual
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
    boolean animando = animacionActiva(ahora);
    float progreso = progresoActual(ahora);
    float desfaseAtaque = desfaseActual(jugador, ahora);
    float rotacion = rotacionActual(jugador, ahora);
    float avance = avanceActual(jugador, ahora);
    float largo = largoVisual();

    float escala = jugador.ESCALA_VISUAL * (jugador.enTorre ? 1.2 : 1);
    PVector centroVisual = new PVector(
      jugador.pos.x, jugador.pos.y - jugador.alturaSalto()
    );
    float orientacionCuerpo = jugador.anguloCuerpo
      + rotacionCuerpoActual(jugador, ahora);
    float anguloMundo = orientacionCuerpo + rotacion;
    float rotacionHoja = tipoAtaque == LINEAL
      ? rotacionHojaCuchilloActual(ahora) : 0;
    float anguloMundoHoja = anguloMundo + rotacionHoja;
    PVector desplazamientoCorte = desplazamientoCorteCuchilloActual(ahora);
    boolean cuchillo = tipoAtaque == LINEAL;
    float centroEmpunadura = cuchillo ? 0 : 5;
    float origenX = (jugador.radio + centroEmpunadura + avance
      + desplazamientoCorte.x) * escala;
    float desplazamientoLateral = desplazamientoCorte.y * escala;
    PVector direccionFrontal = PVector.fromAngle(anguloMundo);
    PVector direccionLateral = PVector.fromAngle(anguloMundo + HALF_PI);
    PVector direccionHoja = PVector.fromAngle(anguloMundoHoja);
    PVector origenMundo = PVector.add(
      centroVisual,
      PVector.mult(direccionFrontal, origenX)
    );
    origenMundo.add(PVector.mult(direccionLateral, desplazamientoLateral));

    // El mango del cuchillo pivota desde el centro de la mano derecha.
    // La espada conserva su punto de origen y su longitud anteriores.
    PVector baseMundo = PVector.add(
      origenMundo,
      PVector.mult(direccionHoja, (cuchillo ? 5 : 2) * escala)
    );
    PVector puntaMundo = PVector.add(
      origenMundo,
      PVector.mult(direccionHoja, (largo + (cuchillo ? 3 : 0)) * escala)
    );

    if (tipoAtaque != CONO) {
      actualizarTrayectoria(baseMundo, puntaMundo, animando, ahora);
      dibujarTrayectoria(jugador, ahora);

      float alfa = animando ? 245 - 25 * sin(progreso * PI) : 245;
      pushMatrix();
      rotate(rotacion);
      if (cuchillo) {
        // La palma derecha queda en el centro del mango mientras gira la hoja.
        translate(jugador.radio + avance + desplazamientoCorte.x,
          desplazamientoCorte.y);
        rotate(rotacionHoja);
        translate(3, 0); // el centro del mango coincide con el punto de agarre.
      } else {
        translate(jugador.radio + centroEmpunadura + avance, 0);
        rotate(rotacionHoja);
      }
      dibujarFormaArma(largo, alfa);
      popMatrix();
    } else {
      trayectoria.clear();
    }
  }
}
