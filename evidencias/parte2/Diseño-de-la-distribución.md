

| Aspecto | Definición |
|---|---|
| **Nombre** | **LFS-Monitor** |
| **Propósito** | Sistema mínimo que vigila un servidor Linux: mide CPU, memoria y disco, y expone esos datos por HTTP en un puerto definido. Registra en el journal una alerta cuando se supera un umbral. |
| **Usuario objetivo** | **Administra:** un administrador de sistemas, por SSH. **Utiliza:** un operador o equipo del laboratorio que consulta las métricas por HTTP. |
| **Hardware objetivo** | VM x86_64 con **[2]** vCPU, **[2 GB]** de RAM y **[10 GB]** de disco, con una interfaz de red. Valores a completar midiendo el sistema con el servicio corriendo (`free -h`, `df -h`). |
| **Componentes principales** | `evidencias\parte2\Componentes-principales.txt` |
