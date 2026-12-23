<?php
/*
 * Copyright 2026 Jeff Nelson
 * Licensed under the Apache License, Version 2.0.
 */
function isAllowedPage(string $page): bool {
	$GLOBALS['checked_page'] = $page;
	return false;
}
