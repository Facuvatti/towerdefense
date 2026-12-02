// Oleadas: bordes aleatorios, reparto no lineal y progresion exponencial.

// Orbes de mutacion: caen al comenzar cada ronda y permanecen un tiempo en el suelo.
class OrbeVioleta extends Entidad {
  float suelo, velocidad = 5.5;
  int aterrizoEn = -1;

  OrbeVioleta(float x, float destinoY) {
    super(x, -24, 13, 1, 0, 0);
    suelo = destinoY;
  }

  void actualizar() {
    if (aterrizoEn < 0) {
      pos.y = min(suelo, pos.y + velocidad);
      if (pos.y >= suelo) aterrizoEn = millis();
    }
  }

  boolean colision(Zombie zombie) {
    return aterrizoEn >= 0 && super.colision(zombie);
  }

  boolean murio() {
    return aterrizoEn >= 0 && millis() - aterrizoEn > 18000;
  }

  void mostrar() {
    float pulso = 1 + sin(frameCount * 0.12) * 0.12;
    noStroke();
    fill(145, 45, 220, 45); ellipse(pos.x, pos.y, 42 * pulso, 42 * pulso);
    fill(100, 25, 175, 220); ellipse(pos.x, pos.y, radio * 2.2, radio * 2.2);
    fill(205, 145, 255); ellipse(pos.x - 3, pos.y - 4, 8, 8);
    stroke(190, 105, 255, 180); strokeWeight(2); noFill();
    ellipse(pos.x, pos.y, radio * 2.8 * pulso, radio * 2.8 * pulso);
    noStroke();
  }
}

// Los orbes se desbloquean a partir de la ronda 7: no aparecen al inicio.
final int OLEADA_INICIAL_ORBES = 7;

void generar_orbes_oleada() {
  if (oleada < OLEADA_INICIAL_ORBES) return;
  int cantidad = 1 + (random(1) < 0.20 ? 1 : 0);
  for (int i = 0; i < cantidad; i++) {
    float x = random(70, max(71, width - 70));
    float y = random(height * 0.30, height * 0.76);
    orbes.add(new OrbeVioleta(x, y));
  }
}
int[] elegir_lados(int n) {   // n lados distintos (0 arriba, 1 der, 2 abajo, 3 izq)
  ArrayList<Integer> l = new ArrayList<Integer>();
  for (int i = 0; i < 4; i++) l.add(i);
  for (int i = l.size()-1; i > 0; i--) {   // mezcla Fisher-Yates
    int j = (int) random(i + 1);
    int t = l.get(i); l.set(i, l.get(j)); l.set(j, t);
  }
  int[] r = new int[n];
  for (int i = 0; i < n; i++) r[i] = l.get(i);
  return r;
}

int[] repartir_enemigos(int total, int lados) {   // pesos al cuadrado: reparto desigual
  float[] w = new float[lados]; float s = 0;
  for (int i = 0; i < lados; i++) { w[i] = pow(random(0.4, 1), 2) + 0.15; s += w[i]; }
  int[] r = new int[lados]; int asignados = 0;
  for (int i = 0; i < lados; i++) { r[i] = floor(total * w[i] / s); asignados += r[i]; }
  r[0] += total - asignados;
  return r;
}

PVector punto_borde(int lado) {
  float m = 30;
  switch (lado) {
    case 0: return new PVector(random(width), -m);
    case 1: return new PVector(width + m, random(height));
    case 2: return new PVector(random(width), height + m);
    default: return new PVector(-m, random(height));
  }
}

int elegir_tipo() {
  float r = random(1);
  // Cada arquetipo se incorpora gradualmente para que la dificultad escale.
  if (oleada >= 12) {
    if (r < 0.06) return SANADOR;
    if (r < 0.13) return REGENERADOR;
    if (r < 0.22) return BERSERKER;
    if (r < 0.31) return DEMOLEDOR;
    if (r < 0.39) return VOLADOR;
    if (r < 0.48) return SALTADOR;
    if (r < 0.63) return 2;
    if (r < 0.82) return 1;
    return 0;
  }
  if (oleada >= 9) {
    if (r < 0.08) return REGENERADOR;
    if (r < 0.18) return BERSERKER;
    if (r < 0.30) return DEMOLEDOR;
    if (r < 0.40) return VOLADOR;
    if (r < 0.52) return SALTADOR;
    if (r < 0.67) return 2;
    if (r < 0.85) return 1;
    return 0;
  }
  if (oleada >= 6) {
    if (r < 0.12) return VOLADOR;
    if (r < 0.25) return SALTADOR;
    if (r < 0.42) return 2;
    if (r < 0.68) return 1;
    return 0;
  }
  if (oleada >= 4 && r < 0.12) return 2;
  if (oleada >= 2 && r < 0.35) return 1;
  return 0;
}

void inicializar_enemigos(int[] lados, int[] cant) {
  for (int i = 0; i < lados.length; i++)
    for (int k = 0; k < cant[i]; k++) {
      PVector p = punto_borde(lados[i]);
      JSONObject personalizada = baseDatos.creacionAleatoria("ZOMBIE");
      if (personalizada != null && random(1) < 0.22)
        zombies.add(new Zombie(p.x, p.y, personalizada));
      else
        zombies.add(new Zombie(p.x, p.y, elegir_tipo()));
    }
}

void iniciar_oleada() {
  oleada++;
  generar_orbes_oleada();
  int total = min(120, round(5 * pow(1.22, oleada - 1)));   // crecimiento exponencial
  int nLados = constrain(1 + oleada / 2, 1, 4);
  int[] lados = elegir_lados(nLados);
  inicializar_enemigos(lados, repartir_enemigos(total, nLados));
  oleadaConJefe = oleada % 5 == 0;   // cada 5 oleadas vienen jefes (uno mas cada vez)
  if (oleadaConJefe)
    for (int i = 0; i < oleada / 5; i++) { PVector p = punto_borde(lados[i % lados.length]); zombies.add(new Zombie(p.x, p.y, JEFE)); }
  bannerT = 120;
}
