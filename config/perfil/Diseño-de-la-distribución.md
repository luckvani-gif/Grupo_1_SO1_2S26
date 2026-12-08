

| Aspecto | Definición |
|---|---|
| **Nombre** | **HachiOS** |
| **Propósito** | Sistema mínimo de monitoreo. Mide CPU, memoria, disco y estado de servicios, guarda el historial en un archivo y registra en el journal una alerta cuando se supera un umbral. |
| **Usuario objetivo** | **Administra:** un administrador de sistemas, por SSH. Lo consulta quien necesite leer el historial, sin permiso de modificarlo. |
| **Hardware objetivo** | VM x86_64 con **[2]** vCPU, **[2 GB]** de RAM y **[10 GB]** de disco, con una interfaz de red. Valores a completar midiendo el sistema con el servicio corriendo (`free -h`, `df -h`). |
| **Componentes principales** | `perfil\Componentes-principales.txt` |
