class OnboardingContents {
  final String title;
  final String image;
  final String desc;

  OnboardingContents({
    required this.title,
    required this.image,
    required this.desc,
  });
}

List<OnboardingContents> contents = [
  OnboardingContents(
    title: "Welcome to SerBisU",  
    image: "assets/image1.png",   
    desc: "Discover a world of convenience and reliability. SerBisU is your one stop solution for all your home service needs", // Fix: Missing closing parenthesis
  ),
  OnboardingContents(
    title: "Find Services",
    image: "assets/image2.png",
    desc: "Browse and book a wide range of services from plumbing and electrical to appliance repair. We've got it all covered",
  ),
  OnboardingContents(
    title: "Track & Manage",
    image: "assets/image3.png",
    desc: "Easily track your service requests and manage your appointments in one place",
  ),
]; 