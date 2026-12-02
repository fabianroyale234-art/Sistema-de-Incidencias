<?php
// Punto de entrada HTTP de ZYPHER. La lógica de negocio se mantiene en PHP/incidencias.php.
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function responder($codigo, $mensaje, $datos = null) {
    http_response_code($codigo);
    echo json_encode(['mensaje' => $mensaje, 'datos' => $datos], JSON_UNESCAPED_UNICODE);
    exit;
}

$accion = $_GET['accion'] ?? '';
$metodo = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$permitidas = [
    'salud' => 'GET', 'historial' => 'GET', 'tiempo' => 'GET',
    'estadisticas' => 'GET', 'registrar' => 'POST', 'listar' => 'GET',
    'detalle' => 'GET', 'responsables' => 'GET', 'asignar' => 'POST',
    'estado' => 'POST', 'solucion' => 'POST', 'cerrar' => 'POST'
];
if (!is_string($accion) || !isset($permitidas[$accion])) responder(404, 'Operación no encontrada.');
if ($metodo !== $permitidas[$accion]) responder(405, 'Método no permitido.');

$datos = [];
if ($metodo === 'POST') {
    $datos = json_decode(file_get_contents('php://input'), true);
    if (!is_array($datos)) responder(400, 'Los datos enviados no son válidos.');
}

try {
    require_once __DIR__ . '/../PHP/conexion.php';
    require_once __DIR__ . '/../PHP/incidencias.php';
    $conexion = conectar();
    procesarIncidencias($conexion, $accion, $datos);
} catch (Throwable $error) {
    error_log($error->getMessage());
    responder(500, 'No se pudo completar la operación. Verifica que Apache, MySQL y la base de datos estén configurados.');
}
