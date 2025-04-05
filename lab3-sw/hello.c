/*
 * Userspace program that communicates with the vga_ball device driver
 * through ioctls
 *
 * Stephen A. Edwards
 * Columbia University
 */

#include <stdio.h>
#include "vga_ball.h"
#include <sys/ioctl.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <string.h>
#include <unistd.h>

int vga_ball_fd;

/* Read and print the background color */
void print_background_color() {
  vga_ball_arg_t vla;

  if (ioctl(vga_ball_fd, VGA_BALL_READ_BACKGROUND, &vla)) {
      perror("ioctl(VGA_BALL_READ_BACKGROUND) failed");
      return;
  }
  printf("%02x %02x %02x\n",
	 vla.background.red, vla.background.green, vla.background.blue);
}

/* Set the background color */
void set_background_color(const vga_ball_color_t *c)
{
  vga_ball_arg_t vla;
  vla.background = *c;
  if (ioctl(vga_ball_fd, VGA_BALL_WRITE_BACKGROUND, &vla)) {
      perror("ioctl(VGA_BALL_SET_BACKGROUND) failed");
      return;
  }
}

void set_position(const vga_position *p)
{
	vga_ball_arg_t vla;
	vla.position = *p;
	if (ioctl(vga_ball_fd, VGA_BALL_WRITE_POSITION, &vla)) {
		perror("ioctl(VGA_BALL_SET_BACKGROUND) failed");
      return;
	}

	// Dummy read to flush the write so that the peripheral sees distinct transactions.
    if (ioctl(vga_ball_fd, VGA_BALL_READ_BACKGROUND, &vla)) {
        perror("ioctl(VGA_BALL_READ_BACKGROUND) failed");
        return;
    }
}

int main()
{
  vga_ball_arg_t vla;
  int i;
  static const char filename[] = "/dev/vga_ball";

  printf("VGA ball Userspace program started\n");

  if ( (vga_ball_fd = open(filename, O_RDWR)) == -1) {
    fprintf(stderr, "could not open %s\n", filename);
    return -1;
  }

  static const vga_ball_color_t black_color = { 0x00, 0x00, 0x00 };

  //set_background_color(&black_color);

  vga_position p;
  p.x = 100;
  p.y = 100;

  set_position(&p);

  vga_position velocity;
  velocity.x = 3;
  velocity.y = 3;

  while (1) {
	p.x += velocity.x;

	if (p.x <= 15 || p.x >= 625)
		velocity.x *= -1;
	if (p.y <= 15 || p.y >= 465)
		velocity.y *= -1;

	set_position(&p);

	usleep(40000);
  }

  printf("VGA BALL Userspace program terminating\n");
  return 0;
}
