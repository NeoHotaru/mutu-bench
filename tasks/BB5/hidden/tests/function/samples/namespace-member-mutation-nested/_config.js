const assert = require('node:assert/strict');

// Hidden test for BB5 (upstream: fix PR #6645). Changes from upstream: the assignment case
// (`ns.inner.value = 2`) is removed, and the warnings are checked by code only (upstream: exactly two
// ILLEGAL_REASSIGNMENT warnings whose message contains '"ns.inner"').
module.exports = defineTest({
	description: 'handles deletion of nested namespace members',
	warnings(warnings) {
		for (const { code } of warnings) {
			assert.ok(['ILLEGAL_REASSIGNMENT', 'MISSING_EXPORT'].includes(code), code);
		}
	}
});
