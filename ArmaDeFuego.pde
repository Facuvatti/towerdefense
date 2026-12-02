// ArmaDeFuego concentra exclusivamente las caracteristicas de los proyectiles.
class ArmaDeFuego extends Arma {
  int perdigones, alcance, perfora;
  float dispersion, velocidad, retroceso, largo;
  JSONArray trazos = null;

  ArmaDeFuego(String nombre, int precio, int dano, int cooldown, int perdigones,
              float dispersion, float velocidad, int alcance, int perfora,
              float retroceso, float largo, color c) {
    super(nombre, precio, dano, cooldown, c);
    this.perdigones = perdigones;
    this.dispersion = dispersion;
    this.velocidad = velocidad;
    this.alcance = alcance;
    this.perfora = perfora;
    this.retroceso = retroceso;
    this.largo = largo;
  }

  ArmaDeFuego(JSONObject def) {
    this(def.getString("nombre", "Arma creada"), def.getInt("precio", 250),
      def.getInt("dano", 25), def.getInt("cadencia", 140),
      def.getInt("perdigones", 1), def.getFloat("dispersion", 0.05),
      def.getFloat("velocidad", 11), def.getInt("alcance", 90),
      def.getInt("perfora", 0), def.getFloat("retroceso", 0.6),
      def.getFloat("largo", 16), def.getInt("tinte", color(255, 205, 95)));
    creacionId = def.getString("id", "");
    trazos = def.getJSONArray("trazos");
  }

  void atacar(Jugador jugador) {
    if (jugador.municion <= 0) {
      jugador.sinBalasT = 40;
      return;
    }

    jugador.municion--;
    PVector boca = PVector.add(jugador.pos,
      PVector.mult(jugador.apuntado, (jugador.radio + largo - 4) * (jugador.enTorre ? 1.2 : 1)));
    disparar(boca, jugador.apuntado);
    particulas.chispas(boca, jugador.angulo);
    jugador.vel.sub(PVector.mult(jugador.apuntado, retroceso));
    shake += retroceso * 2;
  }

  void disparar(PVector boca, PVector dir) {
    for (int i = 0; i < perdigones; i++) {
      float v = perdigones > 1 ? velocidad * random(0.85, 1.05) : velocidad;
      PVector velocidadBala = dir.copy().rotate(random(-dispersion, dispersion)).mult(v);
      balas.add(new Bala(boca.x, boca.y, velocidadBala, dano, alcance, perfora));
    }
  }

  String detalle() {
    String d = "Dano " + dano + (perdigones > 1 ? " x" + perdigones : "")
      + "  |  " + round(60000.0 / cooldown) + " disp/min";
    if (perfora > 0) d += "  |  atraviesa " + perfora;
    return d;
  }

  void mostrar(Jugador jugador) {
    fill(c);
    rect(jugador.radio - 5 + largo / 2, 0, largo, perdigones > 1 ? 6 : 5);
    if (trazos != null && largo > 10)
      dibujarTrazos(trazos, jugador.radio + 3, -jugador.radio * 0.32,
        max(6, largo - 8), jugador.radio * 0.64, c);
  }
}
