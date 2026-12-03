// Arma es la abstraccion comun a cualquier arma del jugador.
// Las subclases implementan su forma concreta de atacar y dibujarse.
abstract class Arma {
  String nombre;
  int dano, cooldown, precio;
  color c;
  String creacionId = "";

  Arma(String nombre, int precio, int dano, int cooldown, color c) {
    this.nombre = nombre;
    this.precio = precio;
    this.dano = dano;
    this.cooldown = cooldown;
    this.c = c;
  }

  abstract void atacar(Jugador jugador);
  abstract void mostrar(Jugador jugador);
  abstract String detalle();
}

ArrayList<Arma> catalogo = new ArrayList<Arma>();

void crearCatalogo() {
  catalogo.clear();

  // Arma inicial: puños, con dos golpes cortos alternados.
  catalogo.add(new ArmaCuerpoACuerpo(
    "Puños", 0, 18, 450, 48, PI / 3.0,
    ArmaCuerpoACuerpo.CONO, 270, color(190, 165, 115)
  ));

  // Cuchillo compacto: mucho daño a un objetivo, pero exige acercarse.
  catalogo.add(new ArmaCuerpoACuerpo(
    "Cuchillo", 0, 78, 850, 42, 0,
    ArmaCuerpoACuerpo.LINEAL, 300, color(220, 225, 215)
  ));

  // Arma comprable: barrido circular amplio, con recuperacion mas lenta.
  catalogo.add(new ArmaCuerpoACuerpo(
    "Espada", 300, 28, 1100, 55, TWO_PI,
    ArmaCuerpoACuerpo.CIRCULAR, 420, color(205, 215, 225)
  ));

  // Armas de fuego.
  catalogo.add(new ArmaDeFuego("Pistola", 0, 25, 140, 1, 0.05, 11, 90, 0, 0.6, 16, color(35)));
  catalogo.add(new ArmaDeFuego("Escopeta", 250, 18, 650, 6, 0.35, 10, 28, 0, 2.0, 24, color(90, 60, 40)));
  catalogo.add(new ArmaDeFuego("Francotirador", 350, 120, 900, 1, 0.0, 18, 90, 3, 2.5, 34, color(50, 60, 50)));
  catalogo.add(new ArmaDeFuego("Ametralladora", 450, 14, 70, 1, 0.12, 12, 80, 0, 0.35, 26, color(60, 60, 70)));
}
