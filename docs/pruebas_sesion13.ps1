param(
    [string]$BaseUrl = "http://localhost/zypher/api/incidencias.php"
)

$ErrorActionPreference = "Stop"
$resultados = @()

function Invoke-ApiTest {
    param(
        [string]$Nombre,
        [string]$Metodo,
        [string]$Accion,
        [int]$Esperado,
        [hashtable]$Datos = @{},
        [hashtable]$Parametros = @{}
    )

    $query = "accion=$Accion"
    foreach ($clave in $Parametros.Keys) {
        $query += "&$clave=$([uri]::EscapeDataString([string]$Parametros[$clave]))"
    }

    $uri = "$BaseUrl?$query"
    $status = 0
    $respuesta = $null

    try {
        if ($Metodo -eq "POST") {
            $json = $Datos | ConvertTo-Json -Depth 5 -Compress
            $r = Invoke-WebRequest -Uri $uri -Method Post -ContentType "application/json; charset=utf-8" -Body $json -UseBasicParsing
        } else {
            $r = Invoke-WebRequest -Uri $uri -Method Get -UseBasicParsing
        }
        $status = [int]$r.StatusCode
        if ($r.Content) { $respuesta = $r.Content | ConvertFrom-Json }
    } catch {
        if ($_.Exception.Response) {
            $status = [int]$_.Exception.Response.StatusCode
            try {
                $stream = $_.Exception.Response.GetResponseStream()
                if ($stream) {
                    $reader = New-Object System.IO.StreamReader($stream)
                    $respuesta = $reader.ReadToEnd() | ConvertFrom-Json
                    $reader.Dispose()
                }
            } catch {}
        } else {
            Write-Host "No se pudo conectar con la API: $($_.Exception.Message)" -ForegroundColor Red
            throw
        }
    }

    $correcto = $status -eq $Esperado
    $script:resultados += [pscustomobject]@{
        Prueba = $Nombre
        Esperado = $Esperado
        Obtenido = $status
        Resultado = if ($correcto) { "APROBADA" } else { "FALLIDA" }
        Mensaje = if ($respuesta) { $respuesta.mensaje } else { "" }
    }
    if ($correcto) {
        Write-Host "[OK] $Nombre ($status)" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] $Nombre: se esperaba $Esperado y se obtuvo $status" -ForegroundColor Red
    }
    return $respuesta
}

Write-Host "PRUEBAS DE LA SESION 13 - SISTEMA ZYPHER" -ForegroundColor Cyan
Write-Host "API: $BaseUrl"
Write-Host ""

# 1. Registrar una incidencia con todos los datos obligatorios.
$registro = Invoke-ApiTest -Nombre "1. Registrar incidencia con datos completos" -Metodo POST -Accion "registrar" -Esperado 201 -Datos @{
    tipo = "Equipos"
    lugar = "Laboratorio de pruebas"
    fecha = (Get-Date -Format "yyyy-MM-dd")
    descripcion = "Prueba automatizada de registro de incidencia."
}

$id = $null
if ($registro -and $registro.datos -and $registro.datos.id) {
    $id = [int]$registro.datos.id
} else {
    Write-Host "La prueba 1 no devolvio un ID. No se pueden ejecutar las pruebas dependientes." -ForegroundColor Red
    throw "No se obtuvo el ID de la incidencia creada."
}

# 2. Intentar registrar sin descripción.
Invoke-ApiTest -Nombre "2. Registrar incidencia sin descripcion" -Metodo POST -Accion "registrar" -Esperado 400 -Datos @{
    tipo = "Equipos"
    lugar = "Laboratorio de pruebas"
    fecha = (Get-Date -Format "yyyy-MM-dd")
    descripcion = ""
} | Out-Null

# 3. Consultar la incidencia recién creada.
Invoke-ApiTest -Nombre "3. Consultar una incidencia existente" -Metodo GET -Accion "detalle" -Esperado 200 -Parametros @{ id = $id } | Out-Null

# 4. Consultar un código que no existe.
Invoke-ApiTest -Nombre "4. Consultar un codigo inexistente" -Metodo GET -Accion "detalle" -Esperado 404 -Parametros @{ id = 2147483647 } | Out-Null

# 5. Asignar un responsable existente (ID 1: Carlos Mendoza).
Invoke-ApiTest -Nombre "5. Asignar un responsable valido" -Metodo POST -Accion "asignar" -Esperado 200 -Datos @{
    id = $id
    responsable_id = 1
} | Out-Null

# 6. Intentar asignar un responsable inexistente.
Invoke-ApiTest -Nombre "6. Asignar un responsable inexistente" -Metodo POST -Accion "asignar" -Esperado 404 -Datos @{
    id = $id
    responsable_id = 2147483647
} | Out-Null

# 7. Cambiar la incidencia asignada a En atención.
Invoke-ApiTest -Nombre "7. Actualizar incidencia pendiente a En atencion" -Metodo POST -Accion "estado" -Esperado 200 -Datos @{
    id = $id
    estado = "En atención"
    observacion = "Prueba automatizada de cambio de estado."
} | Out-Null

# 8. Intentar cerrar sin haber registrado una solución.
Invoke-ApiTest -Nombre "8. Cerrar una incidencia sin solucion" -Metodo POST -Accion "cerrar" -Esperado 400 -Datos @{
    id = $id
    observacion = "Intento de cierre sin solución."
} | Out-Null

Write-Host ""
Write-Host "RESUMEN DE RESULTADOS" -ForegroundColor Cyan
$resultados | Format-Table -AutoSize

$aprobadas = @($resultados | Where-Object { $_.Resultado -eq "APROBADA" }).Count
$fallidas = @($resultados | Where-Object { $_.Resultado -eq "FALLIDA" }).Count
Write-Host "Aprobadas: $aprobadas / 8"
Write-Host "Fallidas: $fallidas / 8"
Write-Host "ID de incidencia de prueba: $id"
Write-Host "Nota: la incidencia de prueba queda en estado En atención para poder revisar su historial."
