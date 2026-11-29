// Zombie: persigue al objetivo y decide entre rodear, romper o saltar barreras.
final int JEFE = 3;
final int TIEMPO_SALTO_BARRERA = 420;   // milisegundos que cuesta cruzar una barrera saltando
final float[] Z_RADIO   = {10, 8, 15, 22};
final int[]   Z_VIDA    = {55, 30, 160, 700};
final int[]   Z_DANO    = {9, 6, 18, 30};
final int[]   Z_COOLDOWN = {800, 800, 800, 1000};
final float[] Z_VEL     = {1.0, 2.1, 0.7, 0.55};
final int[]   Z_PUNTOS  = {10, 15, 50, 300};
final int[]   Z_BOTIN   = {10, 15, 40, 150};

class Zombie extends Entidad {
  int tipo, puntos, botin;
  float acel, fase = random(TWO_PI);
  color cuerpo;
  JSONObject definicion = null;
  String creacionId = "";
  boolean puedeSaltar = false;
  boolean volador = false;
  int inicioSaltoMs = -1, finSaltoMs = -1, duracionSaltoActualMs = TIEMPO_SALTO_BARRERA;

  Zombie(float x, float y, int tipo) {
    super(x, y, Z_RADIO[tipo], Z_VIDA[tipo], Z_DANO[tipo], Z_COOLDOWN[tipo]);
    this.tipo = tipo;
    vida = vidaMax = round(vida * (1 + 0.07 * oleada));
    velMax = Z_VEL[tipo] * random(0.85, 1.15);
    acel = velMax * 0.2;
    puntos = Z_PUNTOS[tipo]; botin = Z_BOTIN[tipo];
    color[] cuerpos = {color(98, 142, 86), color(150, 128, 76), color(74, 104, 98), color(120, 56, 78)};
    cuerpo = cuerpos[tipo];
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
  }

  Entidad objetivo() {
    Entidad m = null; float md = Float.MAX_VALUE;
    if (!jugador.enTorre) { m = jugador; md = PVector.dist(pos, jugador.pos); }
    if (torre != null) { float d = PVector.dist(pos, torre.pos); if (d < md) { md = d; m = torre; } }
    for (Torre t : torres) { float d = PVector.dist(pos, t.pos); if (d < md) { md = d; m = t; } }
    return m != null ? m : jugador;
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
    return max(1, round(radio));
  }

  void actualizar() {
    Entidad obj = objetivo();
    PVector vectorDirecto = PVector.sub(obj.pos, pos);
    float distanciaDirecta = vectorDirecto.mag();
    PVector directo = vectorDirecto.copy();
    if (directo.magSq() > 0) directo.normalize();

    PVector deseo = directo.copy();
    Barrera barreraElegida = null;
    boolean elegirSalto = false;
    boolean elegirRotura = false;
    boolean enSalto = estaSaltando();

    if (!volador && !enSalto && distanciaDirecta > 0) {
      Barrera candidata = barreraEnLinea(pos, obj.pos, radio + CELDA * 0.8);
      PVector ruta = direccionCampo(pos);

      if (candidata != null) {
        float velocidad = max(0.1, velMax);
        float tiempoDirecto = distanciaDirecta / (velocidad * 60.0);
        int pasos = pasosCampo(pos);
        float tiempoRodeo = pasos < 0 || (pasos > 0 && ruta == null)
          ? Float.POSITIVE_INFINITY
          : max(tiempoDirecto, pasos * CELDA / (velocidad * 60.0));
        float golpesNecesarios = ceil(candidata.vida / (float) danoBarrera());
        float esperaPrimerGolpe = max(0, cooldown - (millis() - ultimoAtaque)) / 1000.0;
        float tiempoRomper = tiempoDirecto + esperaPrimerGolpe
          + max(0, golpesNecesarios - 1) * max(1, cooldown) / 1000.0;
        float tiempoSaltar = tiempoDirecto + duracionSaltoMs() / 1000.0;

        // Se compara el tiempo total estimado de cada alternativa hasta el objetivo.
        if (puedeSaltar && tiempoSaltar < tiempoRodeo && tiempoSaltar <= tiempoRomper) {
          barreraElegida = candidata;
          elegirSalto = true;
          deseo = directo;
        } else if (tiempoRomper < tiempoRodeo) {
          barreraElegida = candidata;
          elegirRotura = true;
          deseo = directo;
        } else if (ruta != null) {
          deseo = ruta;
        }
      } else if (ruta != null) {
        deseo = ruta;
      }
    }
    // Un volador o un zombie que ya está saltando continúa en línea recta.
    if (volador || enSalto) deseo = directo;

    acc.add(PVector.mult(deseo, acel));
    for (Zombie o : zombies) if (o != this) {
      PVector e = PVector.sub(pos, o.pos); float m = e.mag();
      if (m > 0 && m < radio + o.radio) acc.add(e.setMag(0.25));
    }
    super.actualizar();
    if (vel.magSq() > 0.04) angulo = vel.heading();

    // Los voladores atraviesan las barreras sin detenerse. Los saltadores las ignoran
    // durante el tiempo del salto; el resto colisiona normalmente.
    if (!volador && !estaSaltando()) {
      for (Barrera b : barreras) {
        if (!b.empujar(this)) continue;
        if (b != barreraElegida) continue;

        if (elegirSalto && puedeSaltar) {
          iniciarSalto();
          break;
        }
        if (elegirRotura && puedeAtacar()) {
          ultimoAtaque = millis();
          b.herir(danoBarrera());
          astillas(new PVector(b.cx, b.cy));
          shake += 0.8;
          break;
        }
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
    if (definicion != null) {
      fill(lerpColor(cuerpo, color(0), 0.35));
      ellipse(0, 0, s*2.0, s*2.0);
      fill(flash > 0 ? color(255) : cuerpo);
      ellipse(0, 0, s*1.65, s*1.65);
      dibujarTrazos(definicion.getJSONArray("trazos"), -s, -s, s*2, s*2,
        definicion.getInt("tinte", color(130,205,115)));
      fill(225,40,40); ellipse(s*0.35,-s*0.2,3,3); ellipse(s*0.35,s*0.2,3,3);
      popMatrix(); barraVida(); return;
    }
    color c = flash > 0 ? color(255) : cuerpo;
    fill(lerpColor(c, color(0), 0.35));
    rect(s*0.9, -s*0.7 + bob, s*1.1, s*0.5); rect(s*0.9, s*0.7 - bob, s*1.1, s*0.5);
    fill(c); rect(0, 0, s*1.6, s*1.9);
    fill(lerpColor(c, color(255), 0.15)); rect(s*0.3, 0, s*1.1, s*1.1);
    fill(225, 40, 40); rect(s*0.7, -s*0.28, 2, 2); rect(s*0.7, s*0.28, 2, 2);
    if (tipo == JEFE) {
      fill(225, 205, 170); rect(s*0.2, -s*0.75, s*0.7, s*0.22); rect(s*0.2, s*0.75, s*0.7, s*0.22);
    }
    popMatrix();
    barraVida();
  }
}
