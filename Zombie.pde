// Zombie: sigue una ruta A* individual y afronta las barreras que bloquean su recorrido.
final int JEFE = 3;
final int SALTADOR = 4, VOLADOR = 5, DEMOLEDOR = 6, BERSERKER = 7, REGENERADOR = 8, SANADOR = 9;
final int TIEMPO_SALTO_BARRERA = 420;
final float[] Z_RADIO    = {10, 8, 15, 22, 12, 9, 18, 11, 14, 10};
final int[]   Z_VIDA     = {55, 30, 160, 700, 90, 48, 240, 85, 180, 95};
final int[]   Z_DANO     = {9, 6, 18, 30, 12, 8, 26, 15, 12, 5};
final int[]   Z_COOLDOWN = {800, 800, 800, 1000, 850, 700, 1200, 650, 900, 1000};
final float[] Z_VEL      = {1.0, 2.1, 0.7, 0.55, 1.25, 1.65, 0.55, 1.35, 0.75, 0.95};
final int[]   Z_PUNTOS   = {10, 15, 50, 300, 35, 40, 85, 45, 65, 70};
final int[]   Z_BOTIN    = {10, 15, 40, 150, 18, 20, 55, 25, 35, 40};

class Zombie extends Entidad {
  int tipo, puntos, botin;
  float acel, fase = random(TWO_PI);
  color cuerpo;
  JSONObject definicion = null;
  String creacionId = "";
  boolean puedeSaltar = false;
  boolean volador = false;
  boolean potenciado = false;
  boolean objetivoEsOrbe = false;
  int inicioSaltoMs = -1, finSaltoMs = -1, duracionSaltoActualMs = TIEMPO_SALTO_BARRERA;
  int ultimoEfectoEspecialMs = 0;
  CaminoZombie camino = new CaminoZombie();
  Entidad objetivoRuta = null;

  Zombie(float x, float y, int tipo) {
    super(x, y, Z_RADIO[tipo], Z_VIDA[tipo], Z_DANO[tipo], Z_COOLDOWN[tipo]);
    this.tipo = tipo;
    vida = vidaMax = round(vida * (1 + 0.07 * oleada));
    velMax = Z_VEL[tipo] * random(0.85, 1.15);
    acel = velMax * (tipo == BERSERKER ? 0.34 : 0.20);
    puntos = Z_PUNTOS[tipo]; botin = Z_BOTIN[tipo];
    color[] cuerpos = {
      color(98,142,86), color(150,128,76), color(74,104,98), color(120,56,78),
      color(176,145,75), color(80,170,190), color(105,83,72), color(170,85,65),
      color(80,145,105), color(115,105,175)
    };
    cuerpo = cuerpos[tipo];
    puedeSaltar = tipo == SALTADOR;
    volador = tipo == VOLADOR;
    ultimoEfectoEspecialMs = millis();
  }

  Zombie(float x, float y, JSONObject def) {
    super(x, y, def.getFloat("radio", 12), def.getInt("vida", 55), def.getInt("dano", 9), def.getInt("cadencia", 800));
    definicion = def; creacionId = def.getString("id", ""); tipo = 0;
    vida = vidaMax = def.getInt("vida", 55);
    velMax = def.getFloat("velocidad", 1.0); acel = def.getFloat("aceleracion", velMax * 0.2);
    puntos = def.getInt("puntos", max(10, vidaMax/2));
    botin = def.getInt("botin", max(10, vidaMax/3));
    cuerpo = def.getInt("tinte", color(130,205,115));
    puedeSaltar = def.getBoolean("puedeSaltar", false);
    volador = def.getBoolean("volador", false);
    ultimoEfectoEspecialMs = millis();
  }

  // Solo los cuatro arquetipos originales pueden absorber orbes.
  // Los seis tipos especiales nuevos y los zombies personalizados quedan excluidos.
  boolean puedeAbsorberOrbe() {
    return definicion == null && tipo >= 0 && tipo <= JEFE;
  }

  void potenciar() {
    if (potenciado || !puedeAbsorberOrbe()) return;
    potenciado = true;
    vidaMax = round(vidaMax * 1.30);
    vida = min(vidaMax, vida + round(vidaMax * 0.30));
    dano = max(1, round(dano * 1.25));
    velMax *= 1.20;
    acel *= 1.20;
  }

  // Se evalua en cada frame cual es el objetivo mas cercano al centro del zombie.
  // Si la identidad del objetivo cambia, se reemplaza inmediatamente su ruta.
  Entidad objetivoMasCercano() {
    Entidad mejor = null;
    float menorDistancia = Float.MAX_VALUE;

    if (!jugador.enTorre) {
      mejor = jugador;
      menorDistancia = PVector.dist(pos, jugador.pos);
    }
    if (torre != null) {
      float distancia = PVector.dist(pos, torre.pos);
      if (distancia < menorDistancia) {
        menorDistancia = distancia;
        mejor = torre;
      }
    }
    for (Torre t : torres) {
      float distancia = PVector.dist(pos, t.pos);
      if (distancia < menorDistancia) {
        menorDistancia = distancia;
        mejor = t;
      }
    }

    // Un orbe solo compite con los objetivos normales si esta mas cerca
    // y existe un trayecto directo libre de barreras.
    if (puedeAbsorberOrbe() && !potenciado) {
      for (OrbeVioleta orbe : orbes) {
        if (orbe.aterrizoEn < 0 || orbe.murio()) continue;
        float distancia = PVector.dist(pos, orbe.pos);
        if (distancia < menorDistancia &&
            trayectoDirectoLibre(pos, orbe.pos, radio)) {
          menorDistancia = distancia;
          mejor = orbe;
        }
      }
    }
    return mejor != null ? mejor : jugador;
  }

  boolean estaSaltando() {
    return puedeSaltar && finSaltoMs > millis();
  }

  int duracionSaltoMs() {
    float distanciaCruce = CELDA + radio * 2;
    float framesNecesarios = distanciaCruce / max(0.1, velMax);
    return constrain(round(framesNecesarios * 1000.0 / 60.0), TIEMPO_SALTO_BARRERA, 2500);
  }

  void iniciarSalto() {
    if (estaSaltando()) return;
    inicioSaltoMs = millis();
    duracionSaltoActualMs = duracionSaltoMs();
    finSaltoMs = inicioSaltoMs + duracionSaltoActualMs;
  }

  float alturaVisual() {
    if (volador) return radio * 0.8;
    if (!estaSaltando()) return 0;
    float progreso = constrain((millis() - inicioSaltoMs) / (float) duracionSaltoActualMs, 0, 1);
    return sin(progreso * PI) * radio * 1.6;
  }

  // El daño crece linealmente con el radio: un zombie de doble tamaño hace el doble de daño.
  int danoBarrera() {
    float multiplicador = tipo == DEMOLEDOR || tipo == JEFE ? 2.5 : 1.0;
    return max(1, round(radio * multiplicador));
  }

  void aplicarHabilidadEspecial() {
    int ahora = millis();
    if (tipo == REGENERADOR && ahora - ultimoEfectoEspecialMs >= 1500) {
      vida = min(vidaMax, vida + 4);
      ultimoEfectoEspecialMs = ahora;
      particulas.emitir(pos, 3, color(105, 235, 145), 0.4, 1.5, 3, 18, 0, TWO_PI);
    } else if (tipo == SANADOR && ahora - ultimoEfectoEspecialMs >= 1800) {
      ultimoEfectoEspecialMs = ahora;
      for (Zombie aliado : zombies) {
        if (aliado == this || aliado.murio() || PVector.dist(pos, aliado.pos) > 95) continue;
        int antes = aliado.vida;
        aliado.vida = min(aliado.vidaMax, aliado.vida + 7);
        if (aliado.vida > antes)
          particulas.emitir(aliado.pos, 4, color(145, 205, 255), 0.5, 2, 3, 20, 0, TWO_PI);
      }
    }
    if (tipo == BERSERKER) {
      float salud = constrain(vida / (float) max(1, vidaMax), 0, 1);
      float furia = 1.0 + (1.0 - salud) * 0.75;
      velMax = Z_VEL[tipo] * furia;
      acel = velMax * 0.34;
    }
  }

  void actualizar() {
    aplicarHabilidadEspecial();
    // La seleccion del objetivo se hace en TODOS los frames.
    Entidad candidato = objetivoMasCercano();
    boolean cambioObjetivo = candidato != objetivoRuta;
    if (cambioObjetivo) objetivoRuta = candidato;
    objetivoEsOrbe = candidato instanceof OrbeVioleta;

    // Los orbes nunca activan A*: se persiguen en linea recta y solo si
    // no hay barreras bloqueando el trayecto.
    int celdaObjetivoActual = celdaDePosicion(candidato.pos);
    boolean cambioCeldaObjetivo = celdaObjetivoActual != camino.celdaObjetivo;
    boolean cambioMapa = camino.revision != revisionMapaBarrera;
    boolean recalcularPorMovimiento = cambioCeldaObjetivo && !camino.rutaParcial;
    if (objetivoEsOrbe) {
      if (cambioObjetivo || cambioMapa) {
        camino.objetivo = candidato;
        camino.celdas = new int[0];
        camino.siguiente = 0;
        camino.revision = revisionMapaBarrera;
        camino.celdaObjetivo = celdaObjetivoActual;
        camino.rutaParcial = false;
      }
    } else if (!volador && (cambioObjetivo || recalcularPorMovimiento || cambioMapa)) {
      camino.recalcular(this, objetivoRuta);
    } else if (camino.rutaParcial && cambioCeldaObjetivo) {
      // El objetivo puede moverse mientras el zombie avanza hacia una barrera.
      // Actualiza su celda sin lanzar otra busqueda A* cada pocos pixeles.
      camino.celdaObjetivo = celdaObjetivoActual;
    }

    PVector directo = PVector.sub(objetivoRuta.pos, pos);
    if (directo.magSq() > 0.001) directo.normalize();

    boolean enSalto = estaSaltando();
    PVector deseo = directo.copy();
    if (!volador && !enSalto) {
      deseo = camino.direccion(this, objetivoRuta);
      if (deseo.magSq() > 0.001) deseo.normalize();
      else deseo = directo.copy();
    }

    // Steering: corrige la velocidad actual hacia el objetivo, no agrega
    // aceleracion ciega que hace que los zombies se pasen de largo al girar.
    PVector velocidadDeseada = PVector.mult(deseo, velMax);
    PVector persecucion = PVector.sub(velocidadDeseada, vel);
    persecucion.limit(acel);
    acc.add(persecucion);

    // La separacion evita que se amontonen, pero nunca puede dominar la persecucion.
    PVector separacion = new PVector();
    for (Zombie o : zombies) if (o != this) {
      PVector e = PVector.sub(pos, o.pos);
      float m = e.mag();
      float distanciaMinima = radio + o.radio;
      if (m > 0 && m < distanciaMinima) {
        float solape = (distanciaMinima - m) / distanciaMinima;
        separacion.add(e.mult(solape));
      }
    }
    separacion.limit(acel * 0.35);
    acc.add(separacion);

    super.actualizar();
    if (vel.magSq() > 0.04) angulo = vel.heading();

    // Las barreras nuevas no fuerzan un cambio periodico de ruta:
    // si bloquean el trayecto actual, el zombie las salta o las destruye.
    if (!objetivoEsOrbe && !volador && !estaSaltando()) {
      int celdaX = floor(pos.x / (float) CELDA);
      int celdaY = floor(pos.y / (float) CELDA);
      int rango = ceil(radio / CELDA) + 1;
      for (int fy = max(0, celdaY-rango); fy <= min(filas-1, celdaY+rango); fy++) {
        for (int cx = max(0, celdaX-rango); cx <= min(cols-1, celdaX+rango); cx++) {
          Barrera b = obtenerBarreraEnCelda(cx, fy);
          if (b == null || !b.empujar(this)) continue;

          if (puedeSaltar) {
            iniciarSalto();
            break;
          }
          if (puedeAtacar()) {
            ultimoAtaque = millis();
            b.herir(danoBarrera());
            astillas(new PVector(b.cx, b.cy));
            shake += 0.8;
            break;
          }
        }
        if (estaSaltando()) break;
      }
    }

    if (!jugador.enTorre) contacto(jugador);
    if (torre != null) contacto(torre);
    for (Torre t : torres) contacto(t);
  }

  void contacto(Entidad e) {
    if (!colision(e)) return;
    separarDe(e);
    if (!puedeAtacar()) return;
    ultimoAtaque = millis(); e.herir(dano);
    if (e == jugador) { particulas.sangre(e.pos, 6); shake += 4; }
    else { particulas.emitir(pos, 5, color(120, 115, 105), 0.5, 2.5, 4, 20, 0, PI); shake += 1; }
  }

  void mostrar() {
    float s = radio, bob = sin(frameCount*0.25 + fase) * 2;
    float elevacion = alturaVisual();
    pushMatrix(); translate(pos.x, pos.y);
    noStroke(); fill(0, 60);
    ellipse(0, 4, s*2.2, s*1.4);   // sombra: permanece en el suelo
    translate(0, -elevacion);
    rotate(angulo);
    if (potenciado) {
      // Aura intensa de tres capas con pulsos y motas orbitales.
      float pulsoAura = 1 + sin(frameCount * 0.18 + fase) * 0.12;
      noStroke();
      fill(155, 35, 255, 30);
      ellipse(0, 0, s * 5.4 * pulsoAura, s * 5.4 * pulsoAura);
      fill(190, 65, 255, 38);
      ellipse(0, 0, s * 3.9 * pulsoAura, s * 3.9 * pulsoAura);
      noFill();
      stroke(220, 145, 255, 230);
      strokeWeight(3.2);
      ellipse(0, 0, s * 3.15 * pulsoAura, s * 3.15 * pulsoAura);
      stroke(155, 55, 255, 205);
      strokeWeight(2);
      ellipse(0, 0, s * 4.35 * (2 - pulsoAura), s * 4.35 * (2 - pulsoAura));
      for (int i = 0; i < 6; i++) {
        float anguloOrbita = frameCount * 0.055 + fase + TWO_PI * i / 6.0;
        float orbita = s * (1.85 + 0.18 * sin(frameCount * 0.12 + i));
        fill(235, 185, 255, 225);
        noStroke();
        ellipse(cos(anguloOrbita) * orbita, sin(anguloOrbita) * orbita,
          max(2, s * 0.20), max(2, s * 0.20));
      }
      noStroke();
    }
    if (definicion != null) {
      fill(lerpColor(cuerpo, color(0), 0.35));
      ellipse(0, 0, s*2.0, s*2.0);
      color colorPersonalizado = flash > 0 ? color(255) : cuerpo;
      if (potenciado) colorPersonalizado = lerpColor(colorPersonalizado, color(175, 65, 255), 0.72);
      fill(colorPersonalizado);
      ellipse(0, 0, s*1.65, s*1.65);
      if (potenciado) {
        noFill(); stroke(235, 185, 255, 245); strokeWeight(max(1.5, s * 0.12));
        ellipse(0, 0, s * 1.9, s * 1.9);
        noStroke(); fill(255, 220, 255);
        ellipse(s*0.35, -s*0.2, max(3, s*0.22), max(3, s*0.22));
        ellipse(s*0.35, s*0.2, max(3, s*0.22), max(3, s*0.22));
        fill(120, 20, 220, 220);
        triangle(-s*0.45, -s*0.65, -s*0.9, -s*1.1, -s*0.15, -s*0.9);
        triangle(-s*0.45, s*0.65, -s*0.9, s*1.1, -s*0.15, s*0.9);
      }
      dibujarTrazos(definicion.getJSONArray("trazos"), -s, -s, s*2, s*2,
        definicion.getInt("tinte", color(130,205,115)));
      fill(225,40,40); ellipse(s*0.35,-s*0.2,3,3); ellipse(s*0.35,s*0.2,3,3);
      popMatrix(); barraVida(); return;
    }
    color c = flash > 0 ? color(255) : cuerpo;
    if (potenciado) c = lerpColor(c, color(175, 55, 255), 0.72);
    fill(lerpColor(c, color(0), 0.35));
    rect(s*0.9, -s*0.7 + bob, s*1.1, s*0.5); rect(s*0.9, s*0.7 - bob, s*1.1, s*0.5);
    fill(c); rect(0, 0, s*1.6, s*1.9);
    fill(lerpColor(c, color(255), potenciado ? 0.48 : 0.15)); rect(s*0.3, 0, s*1.1, s*1.1);
    if (potenciado) {
      // Placas violetas y crestas para que el cambio se note incluso sin mirar el aura.
      fill(220, 155, 255); rect(-s*0.15, -s*0.58, s*0.55, s*0.22);
      rect(-s*0.15, s*0.58, s*0.55, s*0.22);
      fill(115, 25, 205); triangle(-s*0.45, -s*0.55, -s*1.0, -s*1.05, -s*0.05, -s*0.85);
      triangle(-s*0.45, s*0.55, -s*1.0, s*1.05, -s*0.05, s*0.85);
      fill(255, 225, 255);
      rect(s*0.7, -s*0.28, max(3, s*0.22), max(3, s*0.22));
      rect(s*0.7, s*0.28, max(3, s*0.22), max(3, s*0.22));
    } else {
      fill(225, 40, 40); rect(s*0.7, -s*0.28, 2, 2); rect(s*0.7, s*0.28, 2, 2);
    }
    if (tipo == JEFE || tipo == DEMOLEDOR) {
      fill(225, 205, 170); rect(s*0.2, -s*0.75, s*0.7, s*0.22); rect(s*0.2, s*0.75, s*0.7, s*0.22);
    }
    if (tipo == VOLADOR) {
      fill(125, 205, 220, 190);
      ellipse(-s*0.65, -s*0.75, s*0.9, s*1.2);
      ellipse(-s*0.65, s*0.75, s*0.9, s*1.2);
    }
    if (tipo == SANADOR) {
      noFill(); stroke(155, 195, 255, 190); strokeWeight(2);
      ellipse(0, 0, s*2.4, s*2.4); noStroke();
    }
    if (tipo == BERSERKER && vida < vidaMax * 0.4) {
      noFill(); stroke(255, 95, 45, 210); strokeWeight(2);
      ellipse(0, 0, s*2.8, s*2.8); noStroke();
    }
    popMatrix();
    barraVida();
  }
}


// Resuelve los solapamientos que quedan despues del movimiento de todos los zombies.
// Es una correccion fisica posterior: no modifica objetivos, waypoints ni rutas A*.
void resolverSeparacionZombies() {
  final int ITERACIONES = 32;
  final float MARGEN_SEPARACION = 1.0;

  for (int iteracion = 0; iteracion < ITERACIONES; iteracion++) {
    boolean huboSolapamiento = false;

    for (int i = 0; i < zombies.size(); i++) {
      Zombie a = zombies.get(i);

      for (int j = i + 1; j < zombies.size(); j++) {
        Zombie b = zombies.get(j);

        float dx = a.pos.x - b.pos.x;
        float dy = a.pos.y - b.pos.y;
        float distancia2 = dx * dx + dy * dy;
        float distanciaMinima = a.radio + b.radio + MARGEN_SEPARACION;

        if (distancia2 >= distanciaMinima * distanciaMinima) continue;

        float distancia;
        float nx, ny;

        // Si coinciden exactamente, se usa una direccion estable para poder separarlos.
        if (distancia2 < 0.0001) {
          float anguloSeparacion = ((i * 31 + j * 17) % 360) * PI / 180.0;
          nx = cos(anguloSeparacion);
          ny = sin(anguloSeparacion);
          distancia = 0;
        } else {
          distancia = sqrt(distancia2);
          nx = dx / distancia;
          ny = dy / distancia;
        }

        // Los zombies grandes ofrecen mas resistencia al desplazamiento.
        float inversaMasaA = 1.0 / max(0.0001, a.radio * a.radio);
        float inversaMasaB = 1.0 / max(0.0001, b.radio * b.radio);
        float sumaInversas = inversaMasaA + inversaMasaB;
        float factorA = inversaMasaA / sumaInversas;
        float factorB = inversaMasaB / sumaInversas;

        float correccion = distanciaMinima - distancia + 0.01;
        a.pos.add(nx * correccion * factorA, ny * correccion * factorA);
        b.pos.add(-nx * correccion * factorB, -ny * correccion * factorB);

        // Elimina solamente la velocidad relativa que los estaba acercando.
        float velocidadRelativa = (a.vel.x - b.vel.x) * nx +
                                  (a.vel.y - b.vel.y) * ny;
        if (velocidadRelativa < 0) {
          float impulso = -velocidadRelativa;
          a.vel.add(nx * impulso * factorA, ny * impulso * factorA);
          b.vel.add(-nx * impulso * factorB, -ny * impulso * factorB);
        }

        if (a.vel.magSq() > 0.04) a.angulo = a.vel.heading();
        if (b.vel.magSq() > 0.04) b.angulo = b.vel.heading();
        huboSolapamiento = true;
      }
    }

    if (!huboSolapamiento) break;
  }
}
