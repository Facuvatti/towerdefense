// Tienda dentro de la torre central: solo se abre estando arriba. Pausa el juego mientras esta abierta.
final int T_ARMA = 0, T_MUNICION = 1, T_CURA = 2, T_REPARAR = 3, T_MEJORAR = 4, T_MADERA = 5;
final float FACTOR_COSTO_TORRE = 1.35;
final float FACTOR_MATERIALES_TORRE = 1.22;

int nivelTorreActual() { return torre != null ? torre.nivel : nivelTorreGuardado; }

int precioMejoraTorre() {
  double valor = 120.0 * Math.pow(FACTOR_COSTO_TORRE, max(0, nivelTorreActual() - 1));
  return (int) Math.min((double) Integer.MAX_VALUE, Math.ceil(valor));
}

int materialesMejoraTorre() {
  double valor = Math.pow(FACTOR_MATERIALES_TORRE, max(1, nivelTorreActual()));
  return (int) Math.min((double) Integer.MAX_VALUE, Math.ceil(valor));
}

class ItemTienda {
  int tipo; Arma arma;

  ItemTienda(int tipo, Arma arma) { this.tipo = tipo; this.arma = arma; }

  String nombre() {
    if (tipo == T_ARMA) return arma.nombre;
    if (tipo == T_MUNICION) return "Municion +30";
    if (tipo == T_CURA) return "Botiquin +50 vida";
    if (tipo == T_REPARAR) return "Reparar torre +150";
    if (tipo == T_MADERA) return "Madera +" + round(CANTIDAD_COMPRA_MADERA);
    return "Mejorar torre a nivel " + (torre.nivel + 1);
  }

  String detalle() {
    if (tipo == T_ARMA) return arma.detalle();
    if (tipo == T_MUNICION) return "Balas " + jugador.municion + "/" + jugador.municionMax;
    if (tipo == T_CURA) return "Vida " + jugador.vida + "/" + jugador.vidaMax;
    if (tipo == T_REPARAR) return "Torre " + torre.vida + "/" + torre.vidaMax;
    if (tipo == T_MADERA) return "Para barreras (" + Character.toUpperCase(jugador.controles.get("barrera")) + "). Tenes " + round(madera) + "/" + round(MADERA_MAXIMA);
    return "+200 vida maxima y la repara 200";
  }

  int precio() {
    if (tipo == T_ARMA) return jugador.armas.contains(arma) ? 0 : arma.precio;
    if (tipo == T_MUNICION) return 40;
    if (tipo == T_CURA) return 50;
    if (tipo == T_REPARAR) return 60;
    if (tipo == T_MADERA) return 40;
    return precioMejoraTorre();
  }

  int precioMateriales() { return tipo == T_MEJORAR ? materialesMejoraTorre() : 0; }

  boolean disponible() {   // tiene sentido comprarlo ahora
    if (tipo == T_ARMA) return jugador.arma != arma;
    if (tipo == T_MUNICION) return jugador.tieneArmaDeFuego() && jugador.municion < jugador.municionMax;
    if (tipo == T_CURA) return jugador.vida < jugador.vidaMax;
    if (tipo == T_REPARAR) return torre.vida < torre.vidaMax;
    if (tipo == T_MADERA) return madera < MADERA_MAXIMA;
    return true;
  }

  boolean alcanza() { return monedas >= precio() && materiales >= precioMateriales(); }

  String boton() {
    if (tipo == T_ARMA && jugador.armas.contains(arma)) return jugador.arma == arma ? "EQUIPADA" : "EQUIPAR";
    if (!disponible()) return "---";
    String b = "$" + precio();
    if (precioMateriales() > 0) b += " + " + precioMateriales() + " MAT";
    return b;
  }

  void comprar() {
    int precioPagado = precio();
    monedas -= precioPagado; materiales -= precioMateriales();
    registrarGasto(precioPagado, width/2, height/2);
    if (tipo == T_ARMA) {
      if (!jugador.armas.contains(arma)) jugador.armas.add(arma);
      jugador.equipar(jugador.armas.indexOf(arma));
    }
    else if (tipo == T_MUNICION) jugador.municion = min(jugador.municionMax, jugador.municion + 30);
    else if (tipo == T_CURA) jugador.vida = min(jugador.vidaMax, jugador.vida + 50);
    else if (tipo == T_REPARAR) torre.vida = min(torre.vidaMax, torre.vida + 150);
    else if (tipo == T_MADERA) madera = min(MADERA_MAXIMA, madera + CANTIDAD_COMPRA_MADERA);
    else torre.mejorar();
  }
}

class Tienda {
  ArrayList<ItemTienda> items = new ArrayList<ItemTienda>();
  float px, py, pw, alto;   // geometria del panel, adaptada a la resolucion

  void acomodar() {
    pw = min(600, width * 0.82);
    alto = min(42, (height - 150.0) / (items.size() + 2));
    float ph = 70 + items.size() * alto + 40;
    px = (width - pw) / 2;
    py = max(55, (height - ph) / 2);
  }
  String mensaje = ""; int mensajeT = 0;

  Tienda() {
    for (int i = 1; i < catalogo.size(); i++) items.add(new ItemTienda(T_ARMA, catalogo.get(i)));
    items.add(new ItemTienda(T_ARMA, catalogo.get(0)));   // para volver al arma cuerpo a cuerpo inicial
    items.add(new ItemTienda(T_MUNICION, null));
    items.add(new ItemTienda(T_CURA, null));
    items.add(new ItemTienda(T_REPARAR, null));
    items.add(new ItemTienda(T_MADERA, null));
    items.add(new ItemTienda(T_MEJORAR, null));
  }

  void agregarArma(Arma arma) {
    for(ItemTienda item:items)
      if(item.tipo==T_ARMA && item.arma==arma) return;
    int indicePistola=items.size();
    for(int i=0;i<items.size();i++)
      if(items.get(i).tipo==T_ARMA && items.get(i).arma==catalogo.get(0)) { indicePistola=i; break; }
    items.add(indicePistola,new ItemTienda(T_ARMA,arma));
  }

  float filaY(int i) { return py + 70 + i * alto; }

  int filaBajoMouse() {
    acomodar();
    for (int i = 0; i < items.size(); i++)
      if (mouseLogicoX() > px + 12 && mouseLogicoX() < px + pw - 12 && mouseLogicoY() > filaY(i) && mouseLogicoY() < filaY(i) + alto - 6) return i;
    return -1;
  }

  void click() {
    int i = filaBajoMouse();
    if (i < 0) return;
    ItemTienda it = items.get(i);
    if (!it.disponible()) return;
    if (!it.alcanza()) { mensaje = it.precioMateriales() > materiales ? "Faltan materiales" : "Falta plata"; mensajeT = 90; return; }
    int precioPagado = it.precio();
    it.comprar();
    mensaje = it.tipo == T_ARMA ? it.arma.nombre + " equipada" : "-$" + precioPagado + "  |  Compra realizada";
    mensajeT = 60;
  }

  void mostrar() {
    acomodar();
    float ph = 70 + items.size() * alto + 40;
    rectMode(CORNER); noStroke();
    fill(0, 140); rect(0, 46, width, height - 46);
    fill(28, 24, 22); rect(px, py, pw, ph);
    fill(70, 58, 48); rect(px, py, pw, 4); rect(px, py + ph - 4, pw, 4);
    texto("TIENDA DE LA TORRE", width/2, py + 26, 24, color(255, 220, 80), CENTER);
    color saldoColor = dineroFlashT > 0 ? color(255, 255, 190) : color(210);
    texto("Nivel de torre " + torre.nivel + "   |   $ " + monedas + "   |   MAT " + materiales,
          width/2, py + 52, 13, saldoColor, CENTER);
    int hover = filaBajoMouse();
    for (int i = 0; i < items.size(); i++) {
      ItemTienda it = items.get(i);
      float y = filaY(i);
      boolean activo = it.disponible() && it.alcanza();
      fill(i == hover && it.disponible() ? color(70, 62, 52) : color(44, 38, 34)); rect(px + 12, y, pw - 24, alto - 6);
      texto(it.nombre(), px + 26, y + 13, 15, it.disponible() ? color(240) : color(130), LEFT);
      texto(it.detalle(), px + 26, y + 29, 11, color(160), LEFT);
      color cb = !it.disponible() ? color(110) : (activo ? color(120, 240, 130) : color(230, 90, 80));
      texto(it.boton(), px + pw - 26, y + 20, 14, cb, RIGHT);
    }
    if (gastoT > 0) {
      float avanceGasto = 1 - gastoT / 48.0;
      int alfaGasto = round(255 * gastoT / 48.0);
      texto("-$" + gastoMonto, px + pw - 66, py + 54 - avanceGasto * 18, 14,
            color(255, 238, 150, alfaGasto), CENTER);
    }
    String pie = mensajeT > 0 ? mensaje : Character.toUpperCase(jugador.controles.get("tienda")) + ": cerrar   |   1-" + jugador.armas.size() + ": cambiar arma";
    texto(pie, width/2, py + ph - 22, 13, mensajeT > 0 ? color(255, 220, 80) : color(170), CENTER);
    if (mensajeT > 0) mensajeT--;
    rectMode(CENTER);
  }
}
