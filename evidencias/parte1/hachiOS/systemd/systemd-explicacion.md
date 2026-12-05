# systemd en hachiOS

- Dependencias: sshd.service arranca despues de network.target (After= solo
  define el orden). WantedBy=multi-user.target hace que inicie en el arranque
  al habilitarlo.
- Supervision: con Restart=on-failure, si el proceso principal muere por un
  fallo, systemd lo vuelve a iniciar. Se comprobo matandolo con SIGKILL.
- Diagnostico: journalctl -u sshd muestra arranques, paradas y errores; ahi se
  ve que senal termino el proceso y cuando se reinicio.
- Frente a scripts de inicio tradicionales: la unidad describe el servicio de
  forma declarativa, systemd resuelve el orden, arranca en paralelo, sigue los
  procesos con cgroups y centraliza los registros.
