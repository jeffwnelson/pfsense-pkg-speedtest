<?php
/*
 * Copyright 2026 Jeff Nelson
 * Licensed under the Apache License, Version 2.0.
 *
 * Usage: launch.php <reservation token> <eight run.sh arguments>
 * Wait for the starter to release the guard. A delayed launch must never
 * consume a newer reservation's inputs or remove its lock.
 */
if ($argc !== 10) {
	exit(2);
}
$run_dir = $argv[7];
$guard = @fopen("$run_dir/guard", 'r+');
if (!$guard || !flock($guard, LOCK_EX) || stream_get_contents($guard) !== $argv[1]
    || !is_file("$run_dir/lock") || !ftruncate($guard, 0)) {
	exit(1);
}
$command = array_merge(['/bin/sh', __DIR__ . '/run.sh'], array_slice($argv, 2));
$process = proc_open($command, [], $pipes);
exit(is_resource($process) ? proc_close($process) : 1);
