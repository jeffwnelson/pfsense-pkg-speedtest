<?php
/*
 * Copyright 2026 Jeff Nelson
 * Licensed under the Apache License, Version 2.0.
 */
require __DIR__ . '/assert.inc';
set_include_path(__DIR__ . '/stubs/pfsense' . PATH_SEPARATOR . get_include_path());
$widget = realpath(__DIR__ . '/../files/usr/local/www/widgets/widgets/speedtest.widget.php');

ob_start();
foreach (['dashboard', 'status', 'start', 'save'] as $request) {
	$_SERVER['SCRIPT_FILENAME'] = $request === 'dashboard' ? '/usr/local/www/index.php' : $widget;
	$_GET = $request === 'status' ? ['act' => 'status'] : [];
	$_POST = match ($request) {
		'start' => ['act' => 'start', 'gateway' => 'WAN'],
		'save' => ['widgetkey' => 'speedtest-0'],
		default => [],
	};
	$checked_page = null;
	http_response_code(200);
	ob_start();
	include $widget;
	$html = ob_get_clean();
	assert_eq('/pkg_edit.php?xml=speedtest.xml', $checked_page, 'check the Speedtest settings privilege');
	assert_eq('', $html, "$request denied without exposing results");
	assert_eq($request === 'dashboard' ? 200 : 403, http_response_code(), "$request status");
}
assert_true(!function_exists('speedtest_start'), 'denied requests stop before loading the runner');
