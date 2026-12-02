<?php
// Punto de entrada HTTP para el sistema ZYPHER.
// La lógica de negocio y las consultas están en PHP/incidencias.php.
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

require_once dirname(__DIR__) . '/PHP/conexion.php';
require_once dirname(__DIR__) . '/PHP/incidencias.php';

function responder($codigo, $mensaje, $datos = null) {
    http_response_code($codigo);
    echo json_encode(
        ['mensaje' => $mensaje, 'datos' => $datos],
        JSON_UNESCAPED_UNICODE
    );
    exit;
}

$accion = $_GET['accion'] ?? '';
$metodo = $_SERVER['REQUEST_METHOD'] ?? 'GET';

$permitidas = [
    'salud' => 'GET',
    'listar' => 'GET',
    'detalle' => 'GET',
    'responsables' => 'GET',
    'historial' => 'GET',
    'tiempo' => 'GET',
    'registrar' => 'POST',
    'asignar' => 'POST',
    'estado' => 'POST',
    'solucion' => 'POST',
    'cerrar' => 'POST'
];

if (!is_string($accion) || !isset($permitidas[$accion])) {
    responder(404, 'Operación no encontrada.');
}
if ($metodo !== $permitidas[$accion]) {
    responder(405, 'Método no permitido.');
}

$datos = [];
if ($metodo === 'POST') {
    $contenido = file_get_contents('php://input');
    $datos = json_decode($contenido, true);
    if (!is_array($datos)) {
        responder(400, 'Los datos enviados no son válidos.');
    }
}

try {
    $conexion = conectar();
    procesarIncidencias($conexion, $accion, $datos);
} catch (Throwable $error) {
    if (isset($conexion) && $conexion instanceof PDO && $conexion->inTransaction()) {
        $conexion->rollBack();
    }
    error_log($error->getMessage());
    responder(500, 'No se pudo completar la operación. Verifica MySQL y la configuración de la base de datos.');
}
