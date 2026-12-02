// ArmaCuerpoACuerpo resuelve ataques por cono, barrido circular o estocada lineal.
class ArmaCuerpoACuerpo extends Arma {
  static final int CONO = 0;
  static final int CIRCULAR = 1;
  static final int LINEAL = 2;

  float alcance, apertura;
  int tipoAtaque, duracionAnimacion;
  int inicioAnimacionMs = -1;
  float anguloAtaque = 0;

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

  void mostrar(Jugador jugador) {
    boolean animando = inicioAnimacionMs >= 0 && millis() - inicioAnimacionMs < duracionAnimacion;
    float progreso = animando
      ? constrain((millis() - inicioAnimacionMs) / (float) duracionAnimacion, 0, 1)
      : 1;
    float rotacion = 0;
    if (tipoAtaque == CIRCULAR && animando) {
      rotacion = anguloAtaque - jugador.angulo - PI + progreso * TWO_PI;
    } else if (tipoAtaque == CIRCULAR) {
      rotacion = -QUARTER_PI;
    }

    pushMatrix();
    rotate(rotacion);
    float largoVisual = min(alcance * 0.82, tipoAtaque == LINEAL ? 72 : 45);
    float alfa = animando ? round(255 * (1 - progreso * 0.55)) : 230;

    noStroke();
    fill(90, 65, 42, alfa);
    rect(jugador.radio + 3 + largoVisual * 0.18, 0, 12, 5);
    fill(c, alfa);
    rect(jugador.radio + 10 + largoVisual * 0.55, 0, largoVisual * 0.82, tipoAtaque == LINEAL ? 3 : 5);
    triangle(
      jugador.radio + 10 + largoVisual * 0.96, 0,
      jugador.radio + 10 + largoVisual * 0.76, -3,
      jugador.radio + 10 + largoVisual * 0.76, 3
    );

    if (animando && tipoAtaque == CONO) {
      noFill();
      stroke(c, alfa);
      strokeWeight(2);
      arc(0, 0, alcance * 2, alcance * 2, -apertura * 0.5, apertura * 0.5);
    }
    popMatrix();
    noStroke();
  }
}
