#include <stdio.h>
#include <sys/ioctl.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <errno.h>

#include "user.h" //header file

#include <stdint.h> 
#include <stdlib.h> 

int accelerator_fd;
//static const char *device_node = "/dev/control"; // As per DRIVER_NAME in original control.c 

//^^function for wait_for_image_load ready(keep polling with while loop, return 0 on success)

int load_image_data(uint32_t image_data_word) {
	accelerator_arg_t vla;
	vla.data.image_data = image_data_word;
	if (ioctl(accelerator_fd, ACCEL_LOAD_IMAGE_WORD, &vla)) {
		perror("ioctl(ACCEL_LOAD_IMAGE_WORD) failed");
		return -1;
	}
	return 0;
}

int read_dense_done_sig(uint32_t *dense_done_status) {
	accelerator_arg_t vla;
	if (ioctl(accelerator_fd, CTRL_READ_DENSE_DONE, &vla)) {
		perror("ioctl(ACCEL_DENSE_DONE_SIG) failed");
		return -1;
	}
	//SEND DATA TO USERSPACE MEMORY FOR IT TO POLL AND CHECK VALUE, backwards
	*dense_done_status = vla.data.system_status_val;
	return 0;
}

int read_dense_outputs(dense_array10_t *dense_outputs) {
	accelerator_arg_t vla;
	if (ioctl(accelerator_fd, ACCEL_READ_DENSE_OUTPUTS, &vla)) {
		perror("ioctl(ACCEL_READ_DENSE_OUTPUTS) failed");
		return -1;
	}
	*dense_outputs = vla.data.prob;
	return 0;
}

//static uint32_t create_image_data(int pixel)

int main() {
  accelerator_arg_t vla;
  int control_fd;
  static const char filename[] = "/dev/control";

  printf("Accelerator Userspace program started\n");

  if ( (control_fd = open(filename, O_RDWR)) == -1 ) {
    fprintf(stderr, "could not open %s\n", filename);
    return EXIT_FAILURE;
  }

  /*
 1. GET PIXEL BITS (+2. CONVERSION OF EACH BIT/PIXEL IN IMAGE INTO FULL 32-BIT WORD)
  while (fread(...) = 1) { --> still reading from image file
  --> store reads into array
  --> for each bit in array, convert to 32-bit word with corresponding address ==> pixel_word32
  --> load_image(pixel_word32)
  --> when done, assert image_load_done signal to kernel space to send to fpga
  }
  */

  //3. POLL FOR DENSE DONE SIGNAL
  uint32_t dense_done_status = 0; //at program start, initialize and set low

  while (1) {
	// Error checking for ioctl call
	if (read_dense_done_sig(&dense_done_status) != 0) {
		perror("ioctl(ACCEL_DENSE_DONE_SIG) failed");
		return EXIT_FAILURE;
	}

	//when sig high, break out of loop
	if (dense_done_status == 1) {
		break;
	}
	usleep(50000); //wait 50ms
  }

  //3.5 -- SEND ADDRESS TRIGGER_DENSE_ADDRESSES
  ioctl(accelerator_fd, CONTROL_TRIGGER_DENSE_ADDR, &vla);

  //4. READ OUT DENSE OUTPUTS
  if (read_dense_outputs(&dense_outputs) != 0) {
	perror("ioctl(ACCEL_READ_DENSE_OUTPUTS) failed");
	return EXIT_FAILURE;
  } else {
	for (int i = 0; i < 10; i++) {
		printf("Dense output %d: %u\n", i, dense_outputs.prob_array[i]);
	}
  }

  //5. CLOSE DEVICE KERNEL DRIVER || PROGRAM EXIT (CLOSE(accelerator_fd))?
  printf("Accelerator Userspace program terminating\n");
  return EXIT_SUCCESS;
}
