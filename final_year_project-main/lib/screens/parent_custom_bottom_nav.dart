import 'package:flutter/material.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';

class ParentCustomBottomNavBar extends StatelessWidget {
  final PersistentTabController controller;
  final List<Widget> screens;

  ParentCustomBottomNavBar({required this.controller, required this.screens}) {
    assert(screens.length == 4, "Screens length must match the number of navigation items.");
  }

  List<PersistentBottomNavBarItem> _navBarsItems() {
    return [
      PersistentBottomNavBarItem(
        icon: Icon(Icons.home),
        title: ("Home"),
        activeColorPrimary: Colors.black,
        inactiveColorPrimary: Colors.black,
      ),
      PersistentBottomNavBarItem(
        icon: Icon(Icons.calendar_today),
        title: "Calendar",
        activeColorPrimary: Colors.black,
        inactiveColorPrimary: Colors.black,
      ),
      PersistentBottomNavBarItem(
        icon: Icon(Icons.menu_book), // Changed icon
        title: ("Courses"), // Changed title from Analytics to Courses
        activeColorPrimary: Colors.black,
        inactiveColorPrimary: Colors.black,
      ),
      PersistentBottomNavBarItem(
        icon: Icon(Icons.upload),
        title: ("Submissions"),
        activeColorPrimary: Colors.black,
        inactiveColorPrimary: Colors.black,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return PersistentTabView(
      context,
      controller: controller,
      screens: screens,
      items: _navBarsItems(),
      confineToSafeArea: true,
      backgroundColor: Color(0xFFCCFFE0), // Matches AppBar color
      handleAndroidBackButtonPress: true,
      resizeToAvoidBottomInset: true,
      stateManagement: true,
      navBarStyle: NavBarStyle.style1, // This style changes background color dynamically
    );
  }
}
