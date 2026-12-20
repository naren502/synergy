// Minimal FRIEND_TEST declaration so the core libraries can build without
// the separately downloaded Google Test package.
#pragma once

#define FRIEND_TEST(test_case_name, test_name) \
	friend class test_case_name##_##test_name##_Test
