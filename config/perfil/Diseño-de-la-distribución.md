| Aspecto | Definición |
|---|---|
| **Nombre** | **HachiOS** |
| **Propósito** | Sistema mínimo de monitoreo. Mide CPU, memoria, disco y estado de servicios, guarda el historial en un archivo y registra en el journal una alerta cuando se supera un umbral. |
| **Usuario objetivo** | **Administra:** un administrador de sistemas, por SSH (usuario `admin`, con `su` restringido al grupo `wheel`). **Consulta:** quien necesite leer el historial, sin permiso de modificarlo. |
| **Hardware objetivo** | VM x86_64 con una interfaz de red (adaptador puente, IP por DHCP). Probado con 4 vCPU, 11 GiB de RAM y 20 GB de disco para LFS. Consumo medido: 226 MiB de RAM sin sesión gráfica y 324 MiB con ella; `monitor.service` usa unos 7 MB. |
| **Componentes principales** | `config/perfil/Componentes-principales.txt` |
