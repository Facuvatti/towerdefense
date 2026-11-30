// Torre central: estructura fija que el jugador defiende y a la que se puede subir.
// Si cae, el jugador baja y ya no puede volver a subir.
class TorreCentral extends Entidad {
  int nivel = 1;
  color[] banderas = {color(200, 60, 60), color(60, 110, 200), color(230, 200, 60), color(120, 200, 90)};

  // Radio mayor para una torre central mas imponente; colisiones e interaccion usan el mismo tamaño.
  int inicioAnimacionConstruccion = -1;

  TorreCentral(float x, float y) { super(x, y, 58, 600, 0, 0); }

  void iniciarAnimacionConstruccion() {
    inicioAnimacionConstruccion = millis();
  }

  void mover() {}   // estructura fija: no se mueve

  void mejorar() {   // cada nivel: +200 vida maxima y la repara 200
    nivel++; nivelTorreGuardado = nivel; vidaMax += 200; vida = min(vidaMax, vida + 200);
    particulas.emitir(pos, 30, color(255, 220, 80), 1, 4, 5, 40, 0, PI);
  }

  void mostrar() {
    float d = 1 - vida / (float) vidaMax;   // deterioro de 0 (nueva) a 1 (destruida)
    color piedra = lerpColor(color(124, 116, 104), color(62, 54, 48), d);

    float progresoConstruccion = 1;
    float escalaConstruccion = 1;
    float pulsoBrillo = 0;
    if (inicioAnimacionConstruccion >= 0) {
      float transcurrido = millis() - inicioAnimacionConstruccion;
      progresoConstruccion = constrain(transcurrido / 1050.0, 0, 1);
      // Arranca pequeña, rebota por encima del tamaño normal y se asienta.
      escalaConstruccion = 0.68 + 0.32 * progresoConstruccion
        + 0.20 * sin(progresoConstruccion * PI * 2.2) * (1 - progresoConstruccion);
      pulsoBrillo = (1 - progresoConstruccion) * (0.55 + 0.45 * sin(transcurrido * 0.035));
      if (progresoConstruccion >= 1) inicioAnimacionConstruccion = -1;
    }
    color piedraAnimada = lerpColor(piedra, color(255, 242, 190), pulsoBrillo * 0.72);

    pushMatrix(); translate(pos.x, pos.y); noStroke();
    scale((radio / 34.0) * escalaConstruccion);   // solo cambia el dibujo, no la colision
    fill(0, 80); rect(5, 7, 66, 66);
    fill(flash > 0 ? color(255) : piedraAnimada); rect(0, 0, 62, 62);
    fill(lerpColor(piedraAnimada, color(0), 0.3));   // almenas
    for (int i = -1; i <= 1; i++) {
      rect(i*22, -27, 10, 8); rect(i*22, 27, 10, 8);
      rect(-27, i*22, 8, 10); rect(27, i*22, 8, 10);
    }
    for (int i = 0; i < min(nivel - 1, 12); i++) {
      int indiceBandera = i % banderas.length;
      float anguloBandera = TWO_PI * indiceBandera / banderas.length;
      float sx = cos(anguloBandera) * 27;
      float sy = sin(anguloBandera) * 27;
      fill(40); rect(sx, sy - 8, 2, 16);
      fill(banderas[indiceBandera]); rect(sx + 5, sy - 13, 9, 6);
    }
    fill(lerpColor(piedraAnimada, color(255), 0.12 + pulsoBrillo * 0.48));
    rect(0, 0, 42, 42);   // plataforma
    fill(84, 62, 42); rect(0, 0, 30, 30);                             // piso de madera
    fill(66, 48, 32); rect(0, -7, 30, 2); rect(0, 7, 30, 2);
    stroke(28); strokeWeight(2);                                      // grietas segun deterioro
    if (d > 0.25) { line(-24, -14, -12, -2); line(-12, -2, -16, 8); }
    if (d > 0.5)  { line(14, 10, 24, 22); line(18, -24, 10, -14); }
    if (d > 0.75) { line(-8, 18, 4, 26); line(22, -4, 28, 4); }
    noStroke(); strokeWeight(1);
    popMatrix();

    // Destellos que orbitan la torre durante su aparición.
    if (progresoConstruccion < 1) {
      pushStyle();
      float tiempo = millis() - inicioAnimacionConstruccion;
      float brillo = 0.35 + 0.65 * (1 - progresoConstruccion);
      noFill();
      for (int i = 0; i < 8; i++) {
        float angulo = TWO_PI * i / 8.0 + tiempo * 0.0018;
        float radioDestello = radio + 10 + 9 * sin(tiempo * 0.012 + i * 1.7);
        float sx = pos.x + cos(angulo) * radioDestello;
        float sy = pos.y + sin(angulo) * radioDestello;
        float tam = 2 + 3 * (0.5 + 0.5 * sin(tiempo * 0.025 + i * 2.1));
        stroke(255, 235, 155, 230 * brillo);
        strokeWeight(1.5);
        line(sx - tam, sy, sx + tam, sy);
        line(sx, sy - tam, sx, sy + tam);
      }
      popStyle();
    }

    pushStyle();
    fill(materiales >= materialesMejoraTorre() ? color(120, 255, 145) : color(220));
    textAlign(CENTER, CENTER);
    textSize(11);
    text("MAT " + materiales + "/" + materialesMejoraTorre(), pos.x, pos.y + radio + 13);
    popStyle();
    barraVida();
  }
}
