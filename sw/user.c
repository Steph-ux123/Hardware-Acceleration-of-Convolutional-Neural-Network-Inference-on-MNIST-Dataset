#include <stdio.h>
#include "accelerator.h"
#include "user.h"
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

int accelerator_fd;
int accelerator_running = 0;
int layerOutputStreamIdx[NUM_LAYERS]; // -1 if
#define LAYER1_OUTPUT_SIZE 2028
#define LAYER2_OUTPUT_SIZE 10
const int LAYER_OUTPUT_SIZES[] = {LAYER1_OUTPUT_SIZE, LAYER2_OUTPUT_SIZE};

int layer1Outputs[LAYER1_OUTPUT_SIZE];
int layer2Outputs[LAYER2_OUTPUT_SIZE];

pthread_mutex_t layer1OutputLock = PTHREAD_MUTEX_INITIALIZER;
pthread_t read_layer1_t;

//pthread_mutex_t acceleratorStatesLock = PTHREAD_MUTEX_INITIALIZER;
//accelerator_arg_t accelerator_states;

/* Read and print the background color */
int read_valid_flag(int layer_id) {
	accelerator_arg_t vla;

	if (layer_id == 1) {
		if (ioctl(accelerator_fd, ACCEL_READ_LAYER1_VALID_F, &vla)) {
			perror("ioctl(ACCEL_READ_LAYER1_VALID_F) failed");
			return -1;
		}

		return vla.layer1.valid_flag;
	} else if (layer_id == 2) {
		if (ioctl(accelerator_fd, ACCEL_READ_LAYER2_VALID_F, &vla)) {
			perror("ioctl(ACCEL_READ_LAYER2_VALID_F) failed");
			return -1;
		}

		return vla.layer2.valid_flag;
	} else {
		printf("Not implemented");
		return -1;
	}

	//pthread_mutex_lock(&acceleratorStatesLock);
	//accelerator_states = vla;
	//pthread_mutex_unlock(&acceleratorStatesLock);
}

int read_output_data_byte(int layer_id) {
	accelerator_arg_t vla;

	if (layer_id == 1) {
		if (ioctl(accelerator_fd, ACCEL_READ_LAYER1_OUTPUT, &vla)) {
			perror("ioctl(ACCEL_READ_LAYER1_OUTPUT) failed");
			return -1;
		}

		return vla.layer1.output_byte;
	} else if (layer_id == 2) {
		if (ioctl(accelerator_fd, ACCEL_READ_LAYER2_OUTPUT, &vla)) {
			perror("ioctl(ACCEL_READ_LAYER2_OUTPUT) failed");
			return -1;
		}

		return vla.layer2.output_byte;
	} else {
		printf("Not implemented");
		return -1;
	}
}

static void run_accelerator()
{
	int layerNum = 1;
	pthread_create(&read_layer1_t, NULL, &read_output_layer, &layerNum);
	accelerator_running = 1;
}

static void stop_accelerator()
{
	accelerator_running = 0;
	pthread_join(&read_layer1_t, NULL);
}

static void read_output_layer(int layerNumber)
{
	int layerArrIdx = layerNumber - 1;
	/* 3 states
	 * Option 1: Valid is true, we want to fill the buffer
	 * Option 2: Valid is false, ignore the value, but still fill the buffer
	 * Option 3: Buffer filled, wait for new high flag
	 */
	while (accelerator_running) {
		/* Option 3 */
		if (layerOutputStreamIdx[layerArrIdx] == -1) {
			while(!read_valid_flag(layerNumber)) {
				/* Spin until the condition is met */
				;
			}

			layerOutputStreamIdx[layerArrIdx] = 0;
		} else {
			/* Option 2 */
			if (layerOutputStreamIdx[layerArrIdx] >= LAYER_OUTPUT_SIZES[layerArrIdx]) {
				layerOutputStreamIdx[layerArrIdx] = -1;
				pthread_mutex_unlock(&layer1OutputLock);
			} else {
				/* Option 1 */
				int ret = pthread_mutex_trylock(&layer1OutputLock);
				if (ret != 0 || ret != EBUSY) {
					printf("Lock error!");
					break;
				}

				ret = read_output_data_byte(layerNumber);
				if (ret > 0) {
					switch (layerNumber) {
					case 1:
						layer1Outputs[layerOutputStreamIdx[layerArrIdx]] = ret;
					case 2:
						layer2Outputs[layerOutputStreamIdx[layerArrIdx]] = ret;
					default:
						break;
					}
				}
			}
		}
	}
}

/* Set the background color */
void set_start_flag(int val, int layer_id)
{
	accelerator_arg_t vla;
	if (layer_id == 1) {
		vla.layer1.start_flag = val;
		if (ioctl(accelerator_fd, ACCEL_WRITE_LAYER1_START_F, &vla)) {
			perror("ioctl(VGA_BALL_SET_BACKGROUND) failed");
			return;
		}
	} else if (layer_id == 2) {
		vla.layer2.start_flag = val;
		if (ioctl(accelerator_fd, ACCEL_WRITE_LAYER2_START_F, &vla)) {
			perror("ioctl(VGA_BALL_SET_BACKGROUND) failed");
			return;
		}
	}

}

void set_load_complete_flag(int val, int layer_id)
{
	accelerator_arg_t vla;
	if (layer_id == 1) {
		vla.layer1.load_complete_flag = val;
		if (ioctl(accelerator_fd, ACCEL_WRITE_LAYER1_LOADDONE_F, &vla)) {
			perror("ioctl(VGA_BALL_SET_BACKGROUND) failed");
			return;
		}
	} else if (layer_id == 2) {
		vla.layer2.load_complete_flag = val;
		if (ioctl(accelerator_fd, ACCEL_WRITE_LAYER2_LOADDONE_F, &vla)) {
			perror("ioctl(VGA_BALL_SET_BACKGROUND) failed");
			return;
		}
	}

}

int main()
{
  accelerator_arg_t vla;
  int control_fd;
  static const char filename[] = "/dev/control";

  printf("Accelerator Userspace program started\n");

  if ( (control_fd = open(filename, O_RDWR)) == -1 ) {
    fprintf(stderr, "could not open %s\n", filename);
    return -1;
  }

  /* Open image file and create image buffer */
  FILE *im_fp;
  int image_buffer[784];
  char *image_path = "";
  im_fp = fopen(image_path, "rb");
  if (im_fp == NULL) {
    fprintf(stderr, "could not open %s\n", image_path);
    return -1;
  }
  
  /* Create image word buffer */
  uint32_t image_word = 0;
  unint8_t image_byte = 0;
  int pixel_count = 0;

  while ()

  printf("Accelerator Userspace program terminating\n");
  return 0;

}
