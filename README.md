# 💾 Copia de seguridad con versiones

Script de PowerShell que hace copias de seguridad de tus carpetas a un disco externo, un pendrive o una carpeta de OneDrive/Google Drive. Usa `robocopy`, que ya viene en Windows: no hay que instalar nada.

## Qué hace

- Cada copia va a una carpeta con su fecha:
  ```
  E:\Copias\
  ├── 2026-12-17_2100\Documents\...
  ├── 2026-12-18_2100\Documents\...
  ├── 2026-12-19_2100\Documents\...
  └── registro.txt
  ```
- Guarda solo las **últimas N copias** (7 por defecto) y borra las más viejas. Solo borra carpetas con formato de fecha dentro del destino; nunca toca nada más.
- Se salta lo que no hace falta copiar: `node_modules`, `.git`, cachés y temporales.
- Apunta cada copia en `registro.txt`: cuántos archivos, cuánto ocupa, cuánto tardó y si hubo errores.
- No te deja poner el destino dentro de la carpeta que copias, para que no se copie a sí misma sin fin.

## Uso

```powershell
# Copiar Documentos e Imágenes a un disco externo
.\copia.ps1 -Origen "$env:USERPROFILE\Documents","$env:USERPROFILE\Pictures" -Destino "E:\Copias"

# Guardar 14 versiones en vez de 7
.\copia.ps1 -Origen "$env:USERPROFILE\Documents" -Destino "E:\Copias" -Versiones 14

# Ver las copias que hay y cuánto ocupa cada una
.\copia.ps1 -Destino "E:\Copias" -Listar

# Que se haga sola cada día a las 22:00 (si el PC estaba apagado, la hace al encenderlo)
.\copia.ps1 -Origen "$env:USERPROFILE\Documents" -Destino "E:\Copias" -Programar -Hora 22:00
```

Para quitar la tarea programada:

```powershell
Unregister-ScheduledTask -TaskName 'Copia de seguridad diaria'
```

> Si Windows no deja ejecutar scripts, ábrelo así:
> `powershell -ExecutionPolicy Bypass -File .\copia.ps1 -Destino "E:\Copias" -Listar`

## Restaurar

Cada copia es una carpeta normal: ábrela en el Explorador y copia de vuelta lo que necesites.

## Licencia

MIT
