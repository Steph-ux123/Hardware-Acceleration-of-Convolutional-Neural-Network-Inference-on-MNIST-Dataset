import numpy as np
# Import TensorFlow and use its integrated Keras API
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers

# Import the tensorflow_model_optimization library with the alias tfmot
import tensorflow_model_optimization as tfmot

# Model / data parameters
num_classes = 10
# Define input shape including the channel dimension
input_shape = (28, 28, 1)

# Load the data and split it between train and test sets
# Use tf.keras.datasets.mnist
(x_train, y_train), (x_test, y_test) = tf.keras.datasets.mnist.load_data()

# --- Data Preprocessing (Aligned with Tutorial) ---
# Scale images to the [0, 1] range
x_train = x_train.astype("float32") / 255.0
x_test = x_test.astype("float32") / 255.0

# Add channel dimension for Conv2D input
x_train = np.expand_dims(x_train, -1)
x_test = np.expand_dims(x_test, -1)

print("x_train shape:", x_train.shape)
print(x_train.shape[0], "train samples")
print(x_test.shape[0], "test samples")

# --- Build the model (Aligned with Tutorial Structure) ---
model = tf.keras.Sequential([
    # Specify input_shape directly in the first Conv2D layer
    tf.keras.layers.Conv2D(filters=12, kernel_size=(3, 3), activation='relu', input_shape=input_shape),
    tf.keras.layers.MaxPooling2D(pool_size=(2, 2)),
    tf.keras.layers.Flatten(),
    # Add an intermediate Dense layer like in the tutorial
    tf.keras.layers.Dense(128, activation='relu'),
    # Output layer with 10 units (one for each class)
    tf.keras.layers.Dense(num_classes) # No activation needed here when using from_logits=True
])

# Display model summary
model.summary()

# Training parameters
batch_size = 128
epochs = 15 # Adjust as needed

# Compile the model before training using tf.keras components
model.compile(optimizer='adam',
              # Use SparseCategoricalCrossentropy because labels are integers
              loss=tf.keras.losses.SparseCategoricalCrossentropy(from_logits=True),
              metrics=['accuracy'])

# Train the model
print("\n--- Training Original Model ---")
history = model.fit(x_train, y_train,
                    batch_size=batch_size,
                    epochs=epochs,
                    validation_split=0.1) # Use a portion of training data for validation

# Evaluate the trained model
print("\n--- Evaluating Original Model ---")
score = model.evaluate(x_test, y_test, verbose=0)
print("Test loss:", score[0])
print("Test accuracy:", score[1])

# --- Quantization Aware Training ---
print("\n--- Applying Quantization Aware Training ---")

# Define the quantization aware model function
quantize_model = tfmot.quantization.keras.quantize_model

# *** ADDED CHECK ***
# Verify the model type before attempting quantization
print(f"\nChecking model type before quantization: Is Sequential? {isinstance(model, tf.keras.Sequential)}")
print(f"Model type: {type(model)}\n")

# q_aware stands for quantization aware.
# Apply quantization to the model
try:
    q_aware_model = quantize_model(model)

    # `quantize_model` requires a recompile.
    # Compile using tf.keras components
    q_aware_model.compile(optimizer='adam',
                          loss=tf.keras.losses.SparseCategoricalCrossentropy(from_logits=True),
                          metrics=['accuracy'])

    # Display the summary of the quantization aware model
    q_aware_model.summary()

    # Train the quantization aware model
    print("\n--- Training Quantization Aware Model ---")
    # It's common practice to train the QAT model for a few epochs as well
    q_aware_history = q_aware_model.fit(x_train, y_train,
                                        batch_size=batch_size,
                                        epochs=5, # Fine-tune for a few epochs
                                        validation_split=0.1)

    # Evaluate the quantization aware model
    print("\n--- Evaluating Quantization Aware Model ---")
    q_aware_score = q_aware_model.evaluate(x_test, y_test, verbose=0)
    print("Quantized Test loss:", q_aware_score[0])
    print("Quantized Test accuracy:", q_aware_score[1])

except ValueError as e:
    print(f"\nERROR during quantization: {e}")
    print("This indicates an issue with how TFMOT recognizes the model structure.")
    print("Consider checking TensorFlow/TFMOT versions or environment setup.")

print("\nScript finished!")
